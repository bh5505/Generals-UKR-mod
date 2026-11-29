# DeployMod.ps1 - pack the Ukraine mod overlay, install into userData, create launch shortcut.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\DeployMod.ps1 [-SkipShortcut]
param(
  [switch]$SkipShortcut,
  [switch]$SkipGates,
  [string]$GameDir   = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour',
  [string]$UserData  = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
)
$ErrorActionPreference = 'Stop'
$w = (Get-Location).Path

$ov = Join-Path $w 'mod\uk'
$dist = Join-Path $w 'mod\dist'
$installDir = Join-Path $UserData 'UkraineMod'

# ---- 0. HARD GATES (added 2026-11-27 after two shipped regressions) ----
# These two checks each correspond to a bug that reached the player:
#   * un-dotted sub-objects  -> building renders as nothing + hard crash on HideSubObject
#   * hierarchy name clash   -> model rejected at load, building renders as nothing
# Deploy refuses to run if either fails. Do not bypass (-SkipGates only for deliberate surgery).
if (-not $SkipGates) {
  $gateFail = 0
  Write-Host 'Running pre-deploy gates...'
  $so = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckSubObjects.ps1') 2>&1
  $soOut = $so -join "`n"
  if ($soOut -match 'RESULT: FAIL') {
    Write-Host $soOut
    Write-Host 'GATE FAILED: CheckSubObjects (would crash / invisible model)'
    $gateFail++
  } else { Write-Host '  CheckSubObjects  PASS' }

  $vf = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\ValidateFaction.ps1') 2>&1
  $vfOut = $vf -join "`n"
  if ($vfOut -match 'RESULT: FAIL') {
    Write-Host $vfOut
    Write-Host 'GATE FAILED: ValidateFaction (unresolved model / hierarchy clash)'
    $gateFail++
  } else { Write-Host '  ValidateFaction  PASS' }

  # walk the real build chain: commandset slot -> button -> object -> drawable model.
  # Catches buildable objects that render as nothing (ValidateFaction skips Model=None by design).
  $vb = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\ValidateBuildable.ps1') 2>&1
  $vbOut = $vb -join "`n"
  if ($vbOut -match 'RESULT: FAIL') {
    Write-Host $vbOut
    Write-Host 'GATE FAILED: ValidateBuildable (buildable but invisible)'
    $gateFail++
  } else { Write-Host '  ValidateBuildable PASS' }

  # every CommandSet button must exist (a typo fails the WHOLE mod load, ControlBar.cpp:814-822)
  $vc = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\ValidateCommandSets.ps1') 2>&1
  $vcOut = $vc -join "`n"
  if ($vcOut -match 'RESULT: FAIL') {
    Write-Host $vcOut
    Write-Host 'GATE FAILED: ValidateCommandSets (dangling button / blank powers panel)'
    $gateFail++
  } else { Write-Host '  ValidateCommandSets PASS' }
  $tc = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckTextCoverage.ps1') 2>&1
  $tcOut = $tc -join "`n"
  if ($tcOut -match 'RESULT: FAIL') {
    Write-Host $tcOut
    Write-Host 'GATE FAILED: CheckTextCoverage (player-visible GLA/placeholder text)'
    $gateFail++
  } else { Write-Host '  CheckTextCoverage PASS' }

  $g_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\\CheckCombatModules.ps1') 2>&1
  $g_txt = $g_out -join "`n"
  if ($g_txt -match 'RESULT: (FAIL|1 CHECK)') {
    Write-Host $g_txt
    Write-Host 'GATE FAILED: CheckCombatModules'
    $gateFail++
  } else { Write-Host '  CheckCombatModules PASS' }

  $g_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\\CheckCombatWiring.ps1') 2>&1
  $g_txt = $g_out -join "`n"
  if ($g_txt -match 'RESULT: (FAIL|1 CHECK)') {
    Write-Host $g_txt
    Write-Host 'GATE FAILED: CheckCombatWiring'
    $gateFail++
  } else { Write-Host '  CheckCombatWiring PASS' }

  # nothing but mod data may ship: no editor backups, no junk. A stale .bak was once read out of
  # the packed .big and mistaken for the live file.
  $sh_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckShipHygiene.ps1') 2>&1
  $sh_txt = $sh_out -join "`n"
  if ($sh_txt -match 'RESULT: FAIL') {
    Write-Host $sh_txt
    Write-Host 'GATE FAILED: CheckShipHygiene (junk/backup files would ship)'
    $gateFail++
  } else { Write-Host '  CheckShipHygiene PASS' }

  # a whole-object replacement can silently LOSE fields a name-resolution gate cannot see
  # (real regressions: Technical lost its Ukrainian name, Liutyi lost its cost and gating).
  $of_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckObjectFields.ps1') 2>&1
  $of_txt = $of_out -join "`n"
  if ($of_txt -match 'RESULT: FAIL') {
    Write-Host $of_txt
    Write-Host 'GATE FAILED: CheckObjectFields (object lost a field / reused a base label)'
    $gateFail++
  } else { Write-Host '  CheckObjectFields PASS' }

  # IniSanity: a bare identifier with no '=' aborts the WHOLE file (INI.cpp:400-427) and kills the
  # mod at init; duplicate MappedImage/upgrade definitions make the winner order-dependent.
  $is_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\IniSanity.ps1') 2>&1
  $is_txt = $is_out -join "`n"
  if ($is_txt -match 'RESULT: FAIL') {
    Write-Host $is_txt
    Write-Host 'GATE FAILED: IniSanity (malformed line / duplicate definition)'
    $gateFail++
  } else { Write-Host '  IniSanity PASS' }

  # every field inside a Behavior/Draw block must exist in that module's FieldParse table; an unknown
  # key throws at init and kills the whole mod (INI.cpp:400-427). This is the gate that models what
  # the PARSER accepts, not merely what names resolve.
  $mf_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckModuleFields.ps1') 2>&1
  $mf_txt = $mf_out -join "`n"
  if ($mf_txt -match 'RESULT: FAIL') {
    Write-Host $mf_txt
    Write-Host 'GATE FAILED: CheckModuleFields (undeclared module field)'
    $gateFail++
  } else { Write-Host '  CheckModuleFields PASS' }

  # two definitions of one name is not a load error - INI_LOAD_OVERWRITE makes the LAST one win, and
  # "last" is directory order. That is a silent coin flip that every other gate passes.
  $dp_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckDuplicates.ps1') 2>&1
  $dp_txt = $dp_out -join "`n"
  if ($dp_txt -match 'RESULT: FAIL') {
    Write-Host $dp_txt
    Write-Host 'GATE FAILED: CheckDuplicates (same block defined twice)'
    $gateFail++
  } else { Write-Host '  CheckDuplicates PASS' }

  # does every object the player can SEE actually render a Ukrainian name? Resolves each DisplayName
  # through the shipped CSF rather than counting lines, because three passes claimed this fixed while
  # the Red Team still measured 33/49 GLA labels.
  $dn_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckDisplayNames.ps1') 2>&1
  $dn_txt = $dn_out -join "`n"
  if ($dn_txt -match 'RESULT: FAIL') {
    Write-Host $dn_txt
    Write-Host 'GATE FAILED: CheckDisplayNames (unresolved/foreign/duplicate object name)'
    $gateFail++
  } else { Write-Host '  CheckDisplayNames PASS' }

  # a GeneralImage / Medallion / LoadScreenImage that names nothing renders the BASE-GAME art, silently.
  # That is how the faction select showed Dr. Thrax and Prince Kassad while every gate was green.
  $ui_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckUiRefs.ps1') 2>&1
  $ui_txt = $ui_out -join "`n"
  if ($ui_txt -match 'RESULT: FAIL') {
    Write-Host $ui_txt
    Write-Host 'GATE FAILED: CheckUiRefs (unresolved or foreign UI image)'
    $gateFail++
  } else { Write-Host '  CheckUiRefs PASS' }

  # .wnd files: nothing else gates them. A dangling IMAGE: draws the engine fallback silently;
  # a NAME prefix not matching SpecialPowerShortcutWinName makes ControlBar.cpp:3280-3294
  # resolve nullptr and the shortcut bar renders empty (v2.7 added the first shipped .wnd).
  $wnd_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckWndRefs.ps1') 2>&1
  $wnd_txt = $wnd_out -join "`n"
  if ($wnd_txt -match 'RESULT: FAIL') {
    Write-Host $wnd_txt
    Write-Host 'GATE FAILED: CheckWndRefs (unresolvable WND image / name-prefix mismatch)'
    $gateFail++
  } else { Write-Host '  CheckWndRefs PASS' }

  # W3D draw-state rules (repaired by B-06: retail idiom is legal; self-test proves recall).
  $wd_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckW3DDrawRules.ps1') 2>&1
  $wd_txt = $wd_out -join "`n"
  if ($wd_txt -match 'RESULT: FAIL') {
    Write-Host $wd_txt
    Write-Host 'GATE FAILED: CheckW3DDrawRules (illegal ConditionState model class)'
    $gateFail++
  } else { Write-Host '  CheckW3DDrawRules PASS' }

  # INI field attribution (repaired by B-06: context-stack parser; catches silent no-op fields).
  $if_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckIniFields.ps1') 2>&1
  $if_txt = $if_out -join "`n"
  if ($if_txt -match 'RESULT: FAIL') {
    Write-Host $if_txt
    Write-Host 'GATE FAILED: CheckIniFields (field that is not in the block''s field table)'
    $gateFail++
  } else { Write-Host '  CheckIniFields PASS' }
  # Balance: the A-15 detector set. It was 22 FAIL for three cycles while wired gates passed -
  # exactly the class of gap the unwired-gates lesson exists for. Wired as a hard gate at v2.8.
  $bal_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckBalance.ps1') 2>&1
  $bal_txt = $bal_out -join "`n"
  if ($bal_txt -match 'RESULT: FAIL') {
    Write-Host $bal_txt
    Write-Host 'GATE FAILED: CheckBalance (balance/integration defect)'
    $gateFail++
  } else { Write-Host '  CheckBalance PASS' }
  # MappedImage rects that contain no drawn pixels render as black tiles (the blank-icon class).
  $mr_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckMappedImageRects.ps1') 2>&1
  $mr_txt = $mr_out -join "`n"
  if ($mr_txt -match 'RESULT: FAIL') {
    Write-Host $mr_txt
    Write-Host 'GATE FAILED: CheckMappedImageRects (rect with no ink -> black tile)'
    $gateFail++
  } else { Write-Host '  CheckMappedImageRects PASS' }
  # TextureWidth/Height is the UV divisor (Image.cpp:85-95), not a hint: a declaration that
  # disagrees with the real texture header stretches or crops the image with no crash and no
  # log line. Added 2026-11-29; self-tests with 5 injected cases.
  $ms_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckMappedImageTextureSize.ps1') 2>&1
  $ms_txt = $ms_out -join "`n"
  if ($ms_txt -match 'RESULT: FAIL') {
    Write-Host $ms_txt
    Write-Host 'GATE FAILED: CheckMappedImageTextureSize (declared size != real texture header)'
    $gateFail++
  } else { Write-Host '  CheckMappedImageTextureSize PASS' }

  # a ConditionState / block line whose first token is not a field name is SILENTLY SKIPPED in a release
  # build (INI.cpp:1566 DEBUG_CRASH is compiled out) - so Model = can vanish and every gate stays green
  # while the client dies at init. This is the root cause of the whole boot saga.
  $or_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckOrphans.ps1') 2>&1
  $or_txt = $or_out -join "`n"
  if ($or_txt -match 'RESULT: FAIL') {
    Write-Host $or_txt
    Write-Host 'GATE FAILED: CheckOrphans (silently-skipped line)'
    $gateFail++
  } else { Write-Host '  CheckOrphans PASS' }

  # a CommandButton / module naming a SpecialPower, Science, Upgrade, Weapon or Armour that does not
  # exist throws a BARE INI_INVALID_DATA, which the release build can only report as the generic
  # "serious error" dialog. That is what shipped for a day: two buttons referenced a power nobody wrote.
  $rf_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckReferences.ps1') 2>&1
  $rf_txt = $rf_out -join "`n"
  if ($rf_txt -match 'RESULT: FAIL') {
    Write-Host $rf_txt
    Write-Host 'GATE FAILED: CheckReferences (dangling cross-store reference)'
    $gateFail++
  } else { Write-Host '  CheckReferences PASS' }

  # a construct button that no CommandSet references is content the player can never reach: the
  # button, its cameo and its tooltip all exist and are all dead. CheckCombatWiring only printed a
  # NOTE for a hardcoded four-object list and never failed, so a newly wired object could be
  # unreachable with every gate green. ORG.md 5.3 listed this gate as required for four cycles.
  $rh_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckReachability.ps1') 2>&1
  $rh_txt = $rh_out -join "`n"
  if ($rh_txt -match 'RESULT: FAIL') {
    Write-Host $rh_txt
    Write-Host 'GATE FAILED: CheckReachability (unreachable build button)'
    $gateFail++
  } else { Write-Host '  CheckReachability PASS' }

  # an unindented End inside an EvaEvent closes it early and dumps the trailing SideSounds groups at INI
  # top level, where SideSounds is not a valid block. The release parser only DEBUG_CRASHes on an unknown
  # block (asserts compiled out), so this killed the mod at init with no file and no line - the actual
  # cause of the whole boot saga, inserted by a script that has never been identified.
  $ev_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckEvaBlocks.ps1') 2>&1
  $ev_txt = $ev_out -join "`n"
  if ($ev_txt -match 'RESULT: FAIL') {
    Write-Host $ev_txt
    Write-Host 'GATE FAILED: CheckEvaBlocks (premature EvaEvent terminator)'
    $gateFail++
  } else { Write-Host '  CheckEvaBlocks PASS' }

  # Block nesting across the WHOLE overlay. Until 2026-11-28 this was not wired here at all, and the
  # gate itself could not fail (a prefilter skipped 76 of 91 files and made its FAILURES branch
  # unreachable). It is rewritten and self-tested, so it now earns its place in the ship path: a stray
  # column-0 `End` is the defect class that killed the game at init with no file and no line.
  $bn_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckBlockNesting.ps1') 2>&1
  $bn_txt = $bn_out -join "`n"
  if ($bn_txt -match 'RESULT: FAIL') {
    Write-Host $bn_txt
    Write-Host 'GATE FAILED: CheckBlockNesting (unbalanced block header/End in an overlay INI)'
    $gateFail++
  } else { Write-Host '  CheckBlockNesting PASS (92 files, all headers matched)' }

  # NOTE ON ORDERING: this parity check runs BEFORE the pack (L314) and the install (L337), so it
  # grades the PREVIOUS release, not the one about to ship. It was still useful - evidence that the
  # last deploy was sound - but it could not catch a bad install from this run, and it blocked a valid
  # deploy whenever the tree was a single file ahead of mod\dist (a patch tool's .bak was enough).
  # An authoritative post-install verification runs at the end of the deploy; see POST-INSTALL VERIFY.
  #
  # 2026-11-29: that blocking was not merely annoying, it was a DEADLOCK. This script packs to mod\dist
  # at L336, so "dist must already equal a fresh pack of mod\uk" could only be satisfied by a no-op
  # redeploy. Real content (2 music tracks, UkrMusic.ini, 14 cameo/portrait files) sat undeployed for
  # hours, each deploy attempt dying here. The tree being ahead of dist is the normal pre-pack state, so
  # we pass -IgnoreTreeDrift: the claim that matters - installed == dist - is still enforced below, and
  # the post-install verify proves tested == built == installed on the bytes this run produces.
  $dp_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckDeployParity.ps1') -IgnoreTreeDrift -PreDeploy 2>&1
  $dp_txt = $dp_out -join "`n"
  if ($dp_txt -match 'RESULT: FAIL') {
    Write-Host $dp_txt
    Write-Host 'GATE FAILED: CheckDeployParity (installed archive != built archive)'
    $gateFail++
  } else { Write-Host '  CheckDeployParity PASS' }

  # MappedImages must live in TextureSize_512\ or HandCreated\ (Image.cpp:265-271) - a definition anywhere
  # else is NEVER PARSED, so every button naming it draws as a BLANK but still-clickable box. That was the
  # reported symptom after boot was fixed.
  $mi_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckMappedImageLoadPath.ps1') 2>&1
  $mi_txt = $mi_out -join "`n"
  if ($mi_txt -match 'RESULT: FAIL') {
    Write-Host $mi_txt
    Write-Host 'GATE FAILED: CheckMappedImageLoadPath (image definition outside a loaded directory)'
    $gateFail++
  } else { Write-Host '  CheckMappedImageLoadPath PASS' }
  # A DEBUG-DRAWING FLAG MUST NEVER SHIP. Added 2026-11-29, the hard way.
  #
  # The fleet had 31 gates wired into this file and NOT ONE inspected GameData values. A v2.24
  # release therefore shipped `DebugAI = Yes` - the flag that opened the AI message oracle - with
  # every gate green. That flag is NOT a debug nicety: W3DView.cpp:1921 draws yellow AI path
  # polylines and :1985 a red marker into the world at preprocessor depth 0, outside any
  # `#if RTS_DEBUG`. A player would have seen AI path lines over the battlefield all match.
  #
  # CheckDebugOverlay.ps1 (8/8 self-test) was written for this and only ever ran by hand, because
  # it was registered in Run-GateSuite but not here. That is the exact hole red-team named:
  # "a DebugAI = Yes overlay would ship to the player with every gate green."
  #
  # It is now in the deploy path, so `Release.ps1` cannot ship the flag even if nobody runs the suite.
  $dbo_out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckDebugOverlay.ps1') 2>&1
  $dbo_txt = $dbo_out -join "`n"
  if ($dbo_txt -match 'RESULT: FAIL') {
    Write-Host $dbo_txt
    Write-Host 'GATE FAILED: CheckDebugOverlay (a debug-drawing field is enabled in the ship tree)'
    $gateFail++
  } else { Write-Host '  CheckDebugOverlay PASS' }

  if ($gateFail -gt 0) { throw "Pre-deploy gates failed ($gateFail). Fix the reported issues before deploying." }
}

# ---- 1. sanity: required overlay files ----
$required = @(
  'Data\INI\Science\UkraineScience.ini',
  'Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini',
  'Data\INI\ObjectCreationList\UkraineOCL.ini',
  'Data\INI\SpecialPower\UkraineSpecialPower.ini',
  'Data\INI\CommandButton\UkraineCommandButton.ini',
  'Data\INI\CommandButton\UkraineHandwrittenButtons.ini',
  'Data\INI\CommandSet\UkraineCommandSet.ini',
  'Data\INI\ControlBarScheme\UkraineControlBarScheme.ini',
  'Data\INI\AIData\UkraineAIData.ini',
  'Data\English\generals.csf'
)
$missing = @()
foreach ($r in $required) {
  $p = Join-Path $ov $r
  if (-not (Test-Path $p)) { $missing += $r }
}
# The faction object layer moved from one file into per-object `Ukr-NNN_*.ini` files
# (tools\SplitFactionIni.ps1) so that writers no longer serialise behind a single 1,300-line file.
# Require the layer, not one specific filename.
$factionObjDir = Join-Path $ov 'Data\INI\Object'
$factionFiles = @()
if (Test-Path $factionObjDir) {
  $factionFiles = @(Get-ChildItem $factionObjDir -Filter '*.ini' |
    Where-Object { $_.Name -match '^Ukr-\d{3}_' -or $_.Name -eq 'UkraineFaction.ini' })
}
if ($factionFiles.Count -eq 0) {
  $missing += 'Data\INI\Object\Ukr-NNN_*.ini (faction object layer)'
}
if ($missing.Count -gt 0) {
  Write-Host "MISSING overlay files (waiting on teams):" -ForegroundColor Red
  $missing | ForEach-Object { Write-Host "  $_" }
  exit 1
}
Write-Host "All required overlay files present."

# ---- 2. pack ----
# Only the packed archive is generated here. DO NOT nuke mod\dist: it also holds the friend-facing
# installer and READ-ME-FIRST.md, and `Remove-Item -Recurse` was silently deleting them on every
# deploy (the distribution folder kept "losing" its installer).
if (-not (Test-Path $dist)) { New-Item -ItemType Directory -Path $dist | Out-Null }
$big = Join-Path $dist 'UkraineMod.big'
Write-Host "Packing $ov -> $big ..."
& (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $ov
if (-not (Test-Path $big) -or (Get-Item $big).Length -lt 48) { Write-Host "PACK FAILED" -ForegroundColor Red; exit 1 }
Write-Host ("Packed: {0:N0} bytes" -f (Get-Item $big).Length)

# ---- 2b. distribution extras ----
# mod\dist-src is the SOURCE OF TRUTH for the friend-facing files; they are copied in on every deploy
# so they can never go stale or be quietly lost. (This matters: this script used to delete mod\dist
# wholesale, which silently removed the installer on every single deploy.)
$distSrc = Join-Path $w 'mod\dist-src'
if (Test-Path $distSrc) {
  $extras = @(Get-ChildItem $distSrc -File)
  foreach ($f in $extras) { Copy-Item $f.FullName (Join-Path $dist $f.Name) -Force }
  Write-Host ('Distribution extras: ' + (($extras | ForEach-Object { $_.Name }) -join ', '))
} else {
  Write-Host 'WARNING: mod\dist-src missing - the distribution folder will have no installer.' -ForegroundColor Yellow
}

# ---- 3. install ----
if (-not (Test-Path (Join-Path $GameDir 'Generals.exe'))) {
  Write-Host "Generals.exe not found in $GameDir" -ForegroundColor Red; exit 1
}
New-Item -ItemType Directory -Path $installDir -Force | Out-Null
Copy-Item $big $installDir -Force
Write-Host "Installed to $installDir"
Get-ChildItem $installDir | ForEach-Object { Write-Host ("  {0}  {1:N0} bytes" -f $_.Name, $_.Length) }

# ---- 3a. POST-INSTALL VERIFY (the authoritative one) ----
# The parity gate above ran BEFORE the pack and the install, so it could only grade the previous
# release. This is the check that actually matters: the bytes now sitting in the game folder must be
# the bytes we just built. The boot fix was once "proven, deployed, and still not installed for a
# whole day" because nothing verified after the copy.
$builtHash = (Get-FileHash -LiteralPath $big -Algorithm SHA256).Hash
$installedBig = Join-Path $installDir (Split-Path -Leaf $big)
if (-not (Test-Path -LiteralPath $installedBig)) {
  Write-Host 'POST-INSTALL VERIFY FAILED: the built archive is not present in the install folder' -ForegroundColor Red
  exit 1
}
$installedHash = (Get-FileHash -LiteralPath $installedBig -Algorithm SHA256).Hash
if ($builtHash -ne $installedHash) {
  Write-Host 'POST-INSTALL VERIFY FAILED: installed archive != built archive' -ForegroundColor Red
  Write-Host "  built     $builtHash" -ForegroundColor Red
  Write-Host "  installed $installedHash" -ForegroundColor Red
  exit 1
}
Write-Host "POST-INSTALL VERIFY PASS - installed SHA256 == built SHA256 ($($builtHash.Substring(0,16))...)" -ForegroundColor Green

# ---- 3b. shadow check: nothing else may inject archives into the load order ----
# The engine only ever loads *.big from (a) the exe's working directory, (b) the Generals-1
# InstallPath from the registry, and (c) the single -mod target. It never scans userData in bulk,
# so a stray *.big in userData is inert - but a stray *.big in the EXE DIRECTORY is loaded with
# overwrite=FALSE *before* our -mod overlay, and a directory-shaped -mod loads every *.big inside
# it. Both would let a scratch archive shadow the shipped one. Warn loudly; do not delete game files.
$exeDir = Split-Path -Parent (Join-Path $GameDir 'Generals.exe')
$strays = @(Get-ChildItem $installDir -Filter '*.big' -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -ne 'UkraineMod.big' })
if ($strays.Count -gt 0) {
  Write-Host 'WARNING: extra archives inside the mod directory will ALSO be loaded:' -ForegroundColor Yellow
  $strays | ForEach-Object { Write-Host ("  {0}  {1:N0} bytes" -f $_.Name, $_.Length) }
}
$stockExe = @('AudioEnglishZH.big','AudioZH.big','EnglishZH.big','Gensec.big','GensecZH.big','INIZH.big',
              'MapsZH.big','Music.big','MusicZH.big','PatchZH.big','ShadersZH.big','SpeechEnglishZH.big',
              'SpeechZH.big','TerrainZH.big','TexturesZH.big','W3DEnglishZH.big','W3DZH.big','WindowZH.big')
$oddExe = @(Get-ChildItem $exeDir -Filter '*.big' -File -ErrorAction SilentlyContinue |
            Where-Object { $stockExe -notcontains $_.Name })
if ($oddExe.Count -gt 0) {
  Write-Host 'WARNING: non-stock .big in the game directory (loaded before our overlay):' -ForegroundColor Yellow
  $oddExe | ForEach-Object { Write-Host ("  {0}  {1:N0} bytes" -f $_.Name, $_.Length) }
}

# ---- 4. shortcut ----
# THE ARGUMENT LIST IS PART OF THE PRODUCT, not a convenience. A launch that exits by itself is
# indistinguishable from a crashed mod to a player, so these flags are chosen from measurement:
#
#   -mod UkraineMod   the overlay. A DIRECTORY, so parseMod sets m_modDir and the engine loads every
#                      *.big inside it with overwrite=TRUE (BIGFileSystem.cpp:284-289).
#   -noshellmap        skips the ShellMap1 shell game. WITHOUT it this install self-exits in 20-70 s
#                      on some runs (exit -1, no crash file) - which reads as "your mod crashed".
#                      It also makes the main menu appear immediately instead of on first mouse move
#                      (MainMenu.cpp:944). The only cost is the animated menu background.
#
# Deliberately NOT passed:
#   -xres/-yres     redundant: GlobalData::parseGameDataDefinition() overwrites m_xResolution from
#                   options.ini Resolution AFTER the command line is parsed, and options.ini is
#                   written back by the game. Leave resolution to the engine.
#   -win            redundant and unpersisted: options.ini has no "Windowed" key (GlobalData.cpp:77
#                   parses one, but the file never writes it), so the engine starts windowed anyway.
#   -buildMapCache  a silent no-op: registered under #if RTS_DEBUG only, and this is a release exe
#                   (verified: the string is absent from Generals.exe).
#   -nologo         available in release, but the proven-working launch did not use it. Kept out.
#
# Keep this string in sync with mod\dist-src\Install-UkraineMod.ps1 and tools\VerifyInstall.ps1;
# VerifyInstall.ps1 fails if they disagree.
#
# -setCwd IS LOAD-BEARING, NOT COSMETIC. The engine resolves data\Scripts\SkirmishScripts.scb against the
# WORKING DIRECTORY first and falls through to an archive only if the loose file is absent
# (FileSystem.cpp:228 then :250). A retail copy sits loose in the game's own Data\Scripts\, so it has always
# won and EVERY .scb change we shipped was silently ignored - including the instant-win team dicts, the 32
# army teams and the ScriptsPlayers fix. Pointing -setCwd at a folder holding only our copy makes ours win
# without writing to Program Files. Retail archives still load because BIGFileSystem::init reads "*.big"
# from the CWD AND from the registry InstallPath (BIGFileSystem.cpp:89 and :98).
# See mod\work\SETCWD-SHADOW-FIX.md.
$shadowCwd = Join-Path $installDir 'cwd'
$shadowDir = Join-Path $shadowCwd 'Data\Scripts'
New-Item -ItemType Directory -Path $shadowDir -Force | Out-Null
Copy-Item (Join-Path $ov 'Data\Scripts\SkirmishScripts.scb') (Join-Path $shadowDir 'SkirmishScripts.scb') -Force
Write-Host ('  shadow .scb staged for -setCwd: ' + (Join-Path $shadowDir 'SkirmishScripts.scb'))

# The shadow cwd must ALSO hold the retail archives. BIGFileSystem::init reads "*.big" from the
# working directory (BIGFileSystem.cpp:89) and from the registry InstallPath (:98); this machine has
# no InstallPath, so the cwd is the only source. A cwd with the .scb and no archives gives the engine
# zero archives and it dies at init. Copy what is missing so a redeploy stays instant.
$archCopied = 0
foreach ($bg in (Get-ChildItem $GameDir -Filter '*.big' -ErrorAction SilentlyContinue)) {
  $dstBg = Join-Path $shadowCwd $bg.Name
  if (-not (Test-Path $dstBg)) { Copy-Item $bg.FullName $dstBg -Force; $archCopied++ }
}
$archTotal = @(Get-ChildItem $shadowCwd -Filter '*.big' -ErrorAction SilentlyContinue).Count
Write-Host ('  shadow cwd archives: {0} present ({1} copied now)' -f $archTotal, $archCopied)

# Stage the GameData overlay too. NOT OPTIONAL, and the order is the whole point.
#
# GameEngine.cpp:439 resolves "Data\INI\GameData" BEFORE :457 parses -mod and :459 runs loadMods().
# So an entry packed inside UkraineMod.big is parsed TOO LATE and has no effect. The only route that
# works is a loose file the filesystem can see at :439 - and because -setCwd is parsed in
# paramsForStartup (CommandLine.cpp:1196), before GameEngine::init(), a file in the shadow cwd wins
# by local-disk-first (FileSystem.cpp:228).
#
# The first successful AI-debug run (2026-11-29 04:30, 656 decision lines) depended on a copy of
# this file that a human placed by hand. Nothing produced it, nothing checked it, no tag covered it.
# That is not reproducible, so it is done here instead.
$gdSrc = Join-Path $ov 'Data\INI\GameData.ini'
# THE STALE COPY IS THE DEFECT, NOT THE MISSING FILE (fixed 2026-11-29 04:41).
#   The branch below used to key the cleanup on the file being ABSENT. That is the wrong predicate.
#   mod\uk ships this file with the flag OFF (deliberately - the reasoning has to stay readable at
#   the point of use), so the file is PRESENT and the old code went down the "stage it" path, which
#   copied the overlay into the shadow -setCwd. Correct, harmless, flag off.
#   But it never removed a copy left by a PREVIOUS deploy. Measured on this machine before the fix:
#     ...\UkraineMod\cwd\Data\INI\GameData.ini   3726 bytes   04:34:45   "DebugAI = Yes"
#   That loose file wins over everything (FileSystem.cpp:228 local-disk-first, and -setCwd is parsed
#   in paramsForStartup before GameEngine::init), so a player would have got debug AI path polylines
#   drawn over the battlefield even with the archive and the tree both clean. Deleting the file from
#   mod\uk would NOT have fixed it either - that only takes the branch that removes the copy.
#   So: stage from the tree when the tree has a value to say, and then verify the result on disk.
$gdDir = Join-Path $shadowCwd 'Data\INI'
$stale = Join-Path $gdDir 'GameData.ini'
# ShowObjectHealth is DELIBERATELY EXCLUDED, for the same reason CheckDebugOverlay.ps1 excludes it
# (fixed here 2026-11-29, hours after the gate was fixed): retail ships it as "Yes" in its own
# Data\INI\GameData.ini, so a retail-complete GameData overlay - which is exactly what we now ship to
# stop the network freeze - trips this test. Test-GdDebugOn then returns true, the branch below
# DELETES the shadow copy, and the freeze returns with a green log line saying the file was removed.
# That would have been a silent revert of this very fix. Only test fields retail ships OFF.
$gdDebugFields = @('DebugAI','DebugAIObstacles','ShowClientPhysics','ShowTerrainNormals')
function Test-GdDebugOn {
  param([string]$Path)
  if (-not (Test-Path $Path)) { return $false }
  foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
    $body = ($line -replace ';.*$','').Trim()
    if ($body -eq '') { continue }
    foreach ($f in $gdDebugFields) {
      if ($body -match ('^(?i)' + [regex]::Escape($f) + '\s*=\s*(Yes|True|1)\s*$')) { return $true }
    }
  }
  return $false
}
if (Test-Path $gdSrc) {
  New-Item -ItemType Directory -Path $gdDir -Force | Out-Null
  Copy-Item $gdSrc $stale -Force
  if (Test-GdDebugOn -Path $stale) {
    # Refuse to leave a debug-drawing overlay staged. CheckDebugOverlay guards the ship TREE; this
    # guards the one file that actually reaches the engine, which is a different file.
    Remove-Item $stale -Force
    Write-Host '  WARNING: tree GameData has debug drawing enabled; shadow copy NOT staged and removed.' -ForegroundColor Yellow
    Write-Host '           Set it to No in mod\uk - a player build must never carry debug AI drawing.'
  } else {
    Write-Host ('  shadow GameData staged for -setCwd (debug drawing off): ' + $stale)
  }
} else {
  if (Test-Path $stale) {
    Remove-Item $stale -Force
    Write-Host '  removed stale shadow GameData (no overlay in the tree)'
  }
  Write-Host '  no GameData overlay to stage (normal for a player build)'
}

# -setCwd is ALSO required on the shortcut. See the long note above: without it the engine reads the
# retail loose SkirmishScripts.scb and every AI fix we ship is silently ignored.
#
# This line previously read just '-mod UkraineMod -noshellmap' with the comment
# "reverted 2026-11-28: no InstallPath in registry -> zero archives -> init crash". That comment
# diagnoses the SYMPTOM of a missing step, not a reason to drop the flag: the crash happened because
# the shadow cwd had no archives in it. With the archives copied above, -setCwd is correct and
# necessary. Dropping it here would silently disable the AI data while every gate still passed.
$LaunchArgs = ('-mod UkraineMod -noshellmap -setCwd "{0}"' -f $shadowCwd)
if (-not $SkipShortcut) {
  $desktop = [Environment]::GetFolderPath('Desktop')
  $lnkName = 'Generals - Ukraine.lnk'
  $lnkPath = Join-Path $desktop $lnkName
  $sh = New-Object -ComObject WScript.Shell
  $lnk = $sh.CreateShortcut($lnkPath)
  $lnk.TargetPath = Join-Path $GameDir 'Generals.exe'
  $lnk.Arguments = $LaunchArgs
  $lnk.WorkingDirectory = $GameDir
  $lnk.Description = 'C&C Generals Zero Hour + Ukraine mod (UkraineMod overlay in userData)'
  $lnk.Save()
  Write-Host "Shortcut: $lnkPath"
  Write-Host "Arguments: $LaunchArgs"

  # remove the older short-cut names so no stale, wrong-flag shortcut survives on the Desktop
  foreach ($legacy in @('Generals - Ukraine (Zelenskyy).lnk')) {
    $lp = Join-Path $desktop $legacy
    if (Test-Path $lp) { Remove-Item $lp -Force; Write-Host "Removed stale shortcut: $legacy" }
  }
}

Write-Host "DEPLOY OK"
