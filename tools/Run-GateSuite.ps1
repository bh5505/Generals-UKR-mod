# Run-GateSuite.ps1 - run every gate correctly and report the truth.
#
# WHY THIS EXISTS: a previous one-liner passed -SkipFreshPack to every gate. CheckBalance does not
# accept that parameter, so PowerShell threw, the gate printed no "RESULT:" line, and the wrapper
# counted that as a FAILURE. The suite reported "gates failed: 1 -> CheckBalance" on a healthy
# tree. A check that fails on good input is a broken check, so the driving loop is fixed here:
# each gate is probed for its accepted parameters and invoked accordingly.
#
# 2026-11-29 - TWO REPAIRS, both from the duplicate-ModuleTag near-miss.
#
# (1) VERDICT DETECTION. This suite used to accept only a `RESULT:` line. Gates that print
#     `GATE: PASS` or a bare `PASS ...` and signal through their EXIT CODE were therefore graded
#     WRONG, and three real gates were rejected by the triage on that basis alone. The suite now
#     grades on exit code + a recognised verdict, and treats "exit 1" as FAIL even when the text
#     is ambiguous. Failure is sticky: any one signal of failure wins.
#
# (2) COMPLETENESS. `tools\` held 62 `Check*.ps1` and this suite ran 35 of them. Two thirds of the
#     checks this project had written were not in the pipeline that decides whether anything
#     ships, and "40 of 40 gates PASS" implied coverage that did not exist. CheckModuleSemantics
#     - the only gate that models the duplicate-ModuleTag FATAL - was one of the unwired ones.
#     Every `Check*.ps1` on disk must now be either IN the suite or in $excluded with a written
#     reason. An unaccounted gate is a WARNING and is reported every run.
#
# A gate that exists and is not run is worse than no gate.
param(
  [switch]$SelfTest
)
$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot -Parent
$tools = Join-Path $root 'tools'

# --------------------------------------------------------------------------------------------
# every gate we expect to exist
# --------------------------------------------------------------------------------------------
$gates = @(
  'CheckSubObjects','ValidateFaction','ValidateBuildable','ValidateCommandSets',
  'CheckTextCoverage','CheckCombatModules','CheckCombatWiring','CheckShipHygiene',
  'IniSanity','CheckModuleFields','CheckObjectFields','CheckDuplicates','CheckDisplayNames',
  'CheckUiRefs','CheckReferences','CheckEvaBlocks','CheckMappedImageLoadPath',
  'CheckMappedImageRects','CheckMappedImageTextureSize','CheckW3DFatal','CheckWndRefs','CheckW3DDrawRules',
  'CheckIniFields','CheckBalance','CheckBlockNesting','CheckLoadOrder','CheckRetailTwins',
  'Check-PlaceholderArt','Check-DuplicateCameos','Check-RandomSlotFactions','CheckOrphans','CheckReachability','CheckBigPayloads',
  'CheckSkirmishTeams','CheckAIHasArmy','Resolve-TeamConditions','CheckReservedNames','CheckDebugOverlay',
  'CheckVehicleArmor',
  # Added 2026-11-29 (QA). An object carrying SpectreGunshipUpdate that lacks a
  # GattlingTemplateName, a Contain module, or GattlingStrafeFXParticleSystem can
  # NEVER fire its howitzer: the counter increment at SpectreGunshipUpdate.cpp:639
  # is behind all three. Ukr_Liutyi is currently RED on all three. -SelfTest includes
  # a retail false-positive control (7 real blocks across 5 files, 0 failures).
  'CheckLiutyiFires'

  # ==========================================================================================
  # WIRED 2026-11-29 (integrator) - the 14 gates of the 27 unwired ones that EARNED a place.
  # Each was run against this tree and against its own -SelfTest before being added here.
  # ==========================================================================================

  # THE ONE THAT MATTERS MOST. R3 (duplicate ModuleTag inside one object) is a FATAL rule and
  # is exactly the defect that nearly shipped tonight. 18 self-test rules, every one proven to
  # fire on a planted bad copy; 0 FATAL on our tree AND 0 FATAL on retail, so there is no
  # false-positive risk. Costs ~83 s. Never remove this line.
  'CheckModuleSemantics'

  # DESIGN-LAW L3. A gold five-pointed star reached two SHIPPED player-visible textures
  # (ukr_cb_logo.tga, ukr_ui_factionpage.tga) and survived twelve cycles; only a human caught it.
  # 700 textures, reference-signature correlation, -SelfTest PASS. ~103 s.
  'CheckForbiddenSymbols'

  # Is every unit in an AI army team actually PURCHASABLE from the building that general owns?
  # RED today by design: teamUkrWave2FastZelenskyy and teamUkrWave2MixedZelenskyy cannot build
  # Ukr_GALightTank - Zelenskyy's two Arms Dealer sets are full. Real defect, tracked in
  # mod\work\queue\ROUND7-B3-E1.md. A red gate naming a real problem beats a green one hiding it.
  'CheckAICommandSets'

  # Every Model= and Animation= resolves AND the named HAnim actually registers. Catches the
  # null-HAnim "ASSET ERROR" class that plays no motion while every other gate stays green.
  # Retail-baseline aware: inherited retail findings are listed but do not trip the gate. ~200 s.
  'CheckModelFiles'

  # A top-level keyword the parser does not know throws INI_UNKNOWN_TOKEN from OUTSIDE the
  # per-block try/catch, in an anonymous enum that `catch (ErrorCode)` cannot catch - so it
  # prints "Uncaught Exception during initialization." with no file and no line. This is the
  # root-cause gate for that entire symptom class. ~2 s.
  'CheckUnknownBlocks'

  # Every Draw ConditionState must carry a Model line (Model = None is legal; NO line is fatal).
  # Proven by bisect: removing 8 lines from Ukr_GLAHoleBase crashes the mod. 1287 ConditionStates.
  'CheckDrawStates'

  # A MappedImage that declares TextureWidth=64 over a real 48x48 .tga reads a window the
  # texture does not have. Was live for the three faction-select portraits and was found by eye.
  # 208 blocks. -SelfTest plants broken input AND checks correct input stays silent. ~1.7 s.
  'CheckMappedImageDecl'

  # One definition per MappedImage name. Three generators once emitted the same 29 science names
  # into two files; the engine resolved them by directory load order, so the icon a player saw
  # depended on file sorting. ~1.1 s.
  'CheckImageSources'

  # CSF structural integrity via 8 injected corruptions (bad magic, heap/stack overflow sizes,
  # truncated file, zero labels). 0xFFFF-threshold bugs in the text system are fatal at init.
  # -SelfTest: 8/8 defects caught, baseline clean. ~1.4 s.
  'CheckCsfFatal'

  # Do the SkirmishBuildList Structure names resolve to Objects, and is each template AI-drivable?
  # ~1.4 s, -SelfTest PASS.
  'CheckAiBuildList'

  # INI::scanIndexList THROWS on a token outside its index list, and that ErrorCode is swallowed
  # by GameEngine::init - the same silent-fatal class as above. KindOf / RadarPriority /
  # EditorSorting / weapon-slot typo detection. ~1.7 s.
  'CheckIndexTokens'

  # Case drift on model/texture names. Informational by design (the engine lookup is
  # case-insensitive) but it is the cheapest early warning that an art agent renamed an asset.
  # Its -SelfTest carries the lesson: notes do not change the exit code. ~1.9 s.
  'CheckModelCase'

  # Every SkirmishBuildList must begin with its Command Center and contain exactly one. A list
  # anchored on anything else is never re-based to the AI start position and the AI builds in
  # the wrong place - or not at all - with every other gate green. -SelfTest PASS. ~0.8 s.
  'Check-BuildListCCFirst'

  # The control bar money window is a STATICTEXT window, not part of any drawn image: whatever
  # sits behind it is whatever ukr_cb_base.tga has at that rect. A flat region shipped in v2.26
  # and a player found it. -SelfTest rejects the actual v2.26 texture. ~2.3 s.
  'CheckMoneyPlate'
)

# --------------------------------------------------------------------------------------------
# Deliberately NOT run by this suite, with the reason. Anything here must be re-justified
# whenever it changes; anything that appears in neither $gates nor here is reported as a hole.
# --------------------------------------------------------------------------------------------
$excluded = [ordered]@{
  'CheckDeployParity'          = 'already a HARD gate inside DeployMod.ps1 (and Freeze-And-Pack/Release/VerifyInstall); it measures INSTALL state and is legitimately red until a deploy. Running it here would fail every pre-deploy suite run.'
  'Check-CellFraming'          = 'not a gate by its own declaration: "REVIEW RANKER - this tool never fails a build". THIN/EMPTY/MICRO all fire on correct retail art. Diagnostic.'
  'Check-QaCapKeyGate'         = 'a meta-diagnostic: it PROVES QaCap.ps1 keyDelta does not test the key. Documents a harness defect; it grades the capture tool, not the mod.'
  'Check-StartBuildingBlocks'  = 'probe, not a gate: prints depth/KindOf/Body for 5 hardcoded files, emits no verdict and no exit code. The risk it guards (a block closed early, losing Body/KindOf) is covered by CheckBlockNesting + CheckDrawStates + CheckModuleSemantics.'
  'CheckPolyArgs'              = 'FALSE POSITIVE on valid input: flags @(-0.22,-0.20) and [int]($w*$sc), both of which parse and run correctly (verified). A check that fails on good input is a broken check. DO NOT wire until the regex is fixed.'
  'Check-BlankCameo'           = 'FALSE POSITIVE today: flags GameinfoUkr against a threshold tuned for 60x48 cameos, but the image is 24x22 with 29 colours and luma sd 64.7 - it is not blank. Needs an area-aware threshold before it can gate.'
  'CheckSelectPortraits'       = 'overlaps the wired CheckUiRefs (unresolved or foreign UI image). Real DoD value, but no -SelfTest: add a planted missing portrait, then wire it.'
  'CheckPortraitRender'        = 'it needs a live CAPTURE plus hand-supplied rects (-Capture/-Rects) and exits 2 under -SelfTest: it is an evidence instrument for the capture protocol, not a static gate. Its static half is already covered by the wired CheckMappedImageDecl + CheckMappedImageRects.'
  'CheckTgaRowOrder'           = 'library-level round-trip invariant for ReadTga/WriteTga32, not a tree property. Worth wiring, but it has no -SelfTest - add one first.'
  'CheckSheetNotStale'         = 'a race guard: "is this .tga being written right now". Meaningless in a static pre-deploy suite and it would flake.'
  'CheckUndefinedVars'         = 'authoring-tool lint over tools\Ui*.ps1 only. Real bug class, but it grades the icon generators, not the shipped tree, and has no -SelfTest.'
  'CheckBkx'                   = 'single-asset deep audit of UKRBKX.w3d (pivots, prototype collisions, donor parity). A per-model tool like W3DValidate; the tree-wide equivalents (CheckSubObjects, CheckW3DFatal) are already wired.'
  'CheckBigIntegrity'          = 'depends on mod\dist\UkraineMod.big existing, so it cannot gate an un-built tree; it also needs no proof of firing (I fault-injected a bad magic and it exited 1). CheckBigPayloads - already wired - verifies every packed payload byte, which subsumes the header arithmetic.'
}

# --------------------------------------------------------------------------------------------
# verdict classification - failure is sticky.
#
# Exit codes are NOT all 0-or-1. Some gates use a richer contract; CheckCsfFatal documents
#   0 = all fatal checks passed, 1 = at least one FATAL failed, 2 = ONLY WARN-level findings,
#   3 = file/tooling problem
# so "exit != 0 => FAIL" would grade a warn-only CSF as broken. That is the same class of bug as
# the original -SkipFreshPack one this header describes: a wrapper that lies about a good tree.
# A non-zero exit therefore only OVERRIDES a verdict when the text does not already say PASS.
# --------------------------------------------------------------------------------------------
function Get-Verdict([string]$outText, [int]$exitCode) {
  $lines = $outText -split "`r?`n"
  $verdict = $null
  $vline = ''
  foreach ($l in $lines) {
    if ($l -match '^\s*(RESULT|GATE)\s*:\s*(\S+)') { $verdict = $Matches[2].ToUpper(); $vline = $l.Trim(); continue }
    if ($l -match '^\s*PASS\b') { if (-not $verdict) { $verdict = 'PASS'; $vline = $l.Trim() }; continue }
    if ($l -match '^\s*FAIL\b')  { $verdict = 'FAIL'; $vline = $l.Trim(); continue }
  }

  $isPass = ($verdict -eq 'PASS' -or $verdict -eq 'CLEAN' -or $verdict -eq 'OK')

  if ($isPass) {
    # a PASS verdict with a non-zero exit is only acceptable where the gate DEFINES that exit
    # to mean "passed with warnings". Anything else is a contradiction and must not be green.
    if ($exitCode -eq 0) { return @('PASS', $vline) }
    if ($exitCode -eq 2 -and $outText -match 'warning') { return @('PASS-WARN', $vline) }
    return @('ERRORED', ($vline + "  [contradiction: exit $exitCode with a PASS verdict]"))
  }
  if ($verdict) { return @('FAIL', $vline) }
  if ($exitCode -ne 0) { return @('FAIL', "exit code $exitCode, no verdict line") }
  return @('ERRORED', 'no verdict line and no exit code')
}

function Get-GateParams([string]$path) {
  # read the param() block textually; avoids executing the script to introspect it
  $txt = [System.IO.File]::ReadAllText($path)
  $m = [regex]::Match($txt, '(?s)param\s*\((.*?)\)\s*(?:\r?\n|\z)')
  if (-not $m.Success) { return @() }
  return [regex]::Matches($m.Groups[1].Value, '\[[^\]]*\]\s*\$(\w+)') | ForEach-Object { $_.Groups[1].Value }
}

# --------------------------------------------------------------------------------------------
# THE COMPLETENESS GUARD. Every Check*.ps1 on disk must be in $gates or in $excluded.
# Returns the unaccounted scripts, the stale exclusions, and the accounted count.
# Takes everything as parameters: AGENTS.md - nested functions do not reliably see the
# enclosing script's variables on PowerShell 5.1.
# --------------------------------------------------------------------------------------------
function Get-SuiteCoverage([string]$ToolsDir, [string[]]$GateList, $ExclusionMap) {
  $onDisk = @(Get-ChildItem -Path $ToolsDir -Filter 'Check*.ps1' -File -ErrorAction SilentlyContinue |
              ForEach-Object { $_.BaseName } | Sort-Object -Unique)
  $accounted = @($onDisk | Where-Object { $GateList -contains $_ -or $ExclusionMap.Contains($_) })
  $unaccounted = @($onDisk | Where-Object { -not ($GateList -contains $_) -and -not $ExclusionMap.Contains($_) })
  $inSuite  = @($onDisk | Where-Object { $GateList -contains $_ })
  $inExcl   = @($onDisk | Where-Object { $ExclusionMap.Contains($_) })
  $stale    = @($ExclusionMap.Keys | Where-Object { $onDisk -notcontains $_ })
  return [pscustomobject]@{
    OnDisk      = $onDisk.Count
    InSuite     = $inSuite.Count
    InExcluded  = $inExcl.Count
    Accounted   = $accounted.Count
    Unaccounted = $unaccounted
    Stale       = $stale
  }
}

# --------------------------------------------------------------------------------------------
# -SelfTest: prove the completeness guard can FAIL. A check that has never failed is not a check.
# --------------------------------------------------------------------------------------------
if ($SelfTest) {
  '================================================================'
  ' GATE SUITE - COMPLETENESS GUARD SELF TEST'
  '================================================================'
  $fails = 0
  $fakeName = 'Check-ZZZSweepSelfTestPlaceholder'
  $fakePath = Join-Path $tools ($fakeName + '.ps1')

  # baseline: how many holes today?
  $before = Get-SuiteCoverage -ToolsDir $tools -GateList $gates -ExclusionMap $excluded
  '  baseline : {0} on disk, {1} in suite, {2} excluded, {3} UNACCOUNTED' -f `
      $before.OnDisk, $before.InSuite, $before.InExcluded, $before.Unaccounted.Count

  # T1: a planted, unwired gate must be reported as a hole
  try {
    Set-Content -Path $fakePath -Value '# self-test placeholder - safe to delete' -Encoding ASCII
    $after = Get-SuiteCoverage -ToolsDir $tools -GateList $gates -ExclusionMap $excluded
    if ($after.Unaccounted -contains $fakeName) {
      '  PASS  T1  a planted unwired Check*.ps1 is reported as unaccounted'
    } else {
      '  FAIL  T1  planted gate was NOT reported - the sweep does not work'; $fails++
    }
    # T2: and it must not be silently absorbed into an existing exclusion
    if ($after.InSuite -eq $before.InSuite) {
      '  PASS  T2  the planted gate did not inflate the in-suite count'
    } else {
      '  FAIL  T2  in-suite count moved without a $gates edit'; $fails++
    }
  } finally {
    if (Test-Path $fakePath) { Remove-Item $fakePath -Force }
  }

  # T3: deleting it must return the sweep to baseline
  $after2 = Get-SuiteCoverage -ToolsDir $tools -GateList $gates -ExclusionMap $excluded
  if (-not ($after2.Unaccounted -contains $fakeName) -and $after2.OnDisk -eq $before.OnDisk) {
    '  PASS  T3  after deleting the fake, the sweep returns to baseline'
  } else {
    '  FAIL  T3  the fake survived deletion or the count did not return'; $fails++
  }

  # T4: a real gate that IS in the suite must never be reported as a hole
  if (-not ($after2.Unaccounted -contains 'CheckModuleSemantics')) {
    '  PASS  T4  a wired gate (CheckModuleSemantics) is never reported as a hole'
  } else {
    '  FAIL  T4  a wired gate was reported unaccounted - the sweep is inverted'; $fails++
  }

  # T5: a real exclusion must not be reported as a hole either
  if (-not ($after2.Unaccounted -contains 'Check-CellFraming')) {
    '  PASS  T5  an excluded gate (Check-CellFraming) is not reported as a hole'
  } else {
    '  FAIL  T5  an excluded gate was reported unaccounted'; $fails++
  }

  # T6: an exclusion naming a script that no longer exists must be flagged as stale
  if ($before.Stale.Count -eq 0) {
    '  PASS  T6  no stale exclusions'
  } else {
    '  WARN  T6  {0} exclusion(s) name a script that does not exist: {1}' -f $before.Stale.Count, ($before.Stale -join ', ')
  }

  ''
  if ($fails -eq 0) { 'SELFTEST RESULT: PASS - the sweep fires on a planted hole and stays quiet on real gates'; exit 0 }
  'SELFTEST RESULT: FAIL - {0} assertion(s) failed' -f $fails
  exit 1
}

# --------------------------------------------------------------------------------------------
# run the suite
# --------------------------------------------------------------------------------------------
$results = @()
foreach ($g in $gates) {
  $p = Join-Path $tools ($g + '.ps1')
  if (-not (Test-Path $p)) {
    $results += [pscustomobject]@{ Gate=$g; Status='MISSING'; Detail='file not present' }
    continue
  }
  $accepted = Get-GateParams $p
  $argList = @('-NoProfile','-ExecutionPolicy','Bypass','-File',$p)
  if ($accepted -contains 'SkipFreshPack') { $argList += '-SkipFreshPack' }

  $out = (& powershell @argList 2>&1 | Out-String)
  $code = $LASTEXITCODE
  $v = Get-Verdict -outText $out -exitCode $code
  $detail = $v[1]
  if ($detail.Length -gt 110) { $detail = $detail.Substring(0,110) }
  $results += [pscustomobject]@{ Gate=$g; Status=$v[0]; Detail=$detail }
}

# THE COMPLETENESS GUARD - runs every time, not just under -SelfTest
$cov = Get-SuiteCoverage -ToolsDir $tools -GateList $gates -ExclusionMap $excluded

$pass  = @($results | Where-Object { $_.Status -eq 'PASS' })
$warn  = @($results | Where-Object { $_.Status -eq 'PASS-WARN' })
$fail  = @($results | Where-Object { $_.Status -eq 'FAIL' })
$err   = @($results | Where-Object { $_.Status -eq 'ERRORED' })
$miss  = @($results | Where-Object { $_.Status -eq 'MISSING' })

# every result must land in exactly one bucket, or the count silently under-reports
$bucketed = $pass.Count + $warn.Count + $fail.Count + $err.Count + $miss.Count
if ($bucketed -ne $results.Count) {
  'INCONSISTENT TALLY: {0} results but {1} bucketed - a status is unhandled' -f $results.Count, $bucketed
  $results | Group-Object Status | ForEach-Object { '   status ' + $_.Name + ' x ' + $_.Count }
}

'================================================================'
' GATE SUITE'
'================================================================'
foreach ($r in $results) {
  '  {0,-9} {1,-28} {2}' -f $r.Status, $r.Gate, $r.Detail
}
''
'  gates:    ' + $results.Count
'  PASS:     ' + $pass.Count
'  PASS-WARN:' + $warn.Count
'  FAIL:     ' + $fail.Count
'  ERRORED:  ' + $err.Count
'  MISSING:  ' + $miss.Count
''
'----------------------------------------------------------------'
' COMPLETENESS - every Check*.ps1 in tools\ must be accounted for'
'----------------------------------------------------------------'
'  check*.ps1 on disk : ' + $cov.OnDisk
'  in this suite      : ' + $cov.InSuite
'  explicitly excluded: ' + $cov.InExcluded + '  (each with a written reason)'
'  UNACCOUNTED        : ' + $cov.Unaccounted.Count + '  (' + $cov.Accounted + ' of ' + $cov.OnDisk + ' accounted)'
if ($cov.Unaccounted.Count -eq 0) {
  '  WARN gates         : none'
} else {
  '  WARN gates         : ' + $cov.Unaccounted.Count + '  <- a gate that exists and is not run is'
  '                       worse than no gate: it implies coverage that is not there.'
  foreach ($u in $cov.Unaccounted) { '      UNWIRED  ' + $u }
}
if ($cov.Stale.Count -gt 0) {
  foreach ($s in $cov.Stale) { '      STALE EXCLUSION  ' + $s + '  (no such script)' }
}
''
if (($fail.Count + $err.Count + $miss.Count) -eq 0) {
  if ($cov.Unaccounted.Count -eq 0) {
    'RESULT: PASS - {0} of {1} gates green, {2} passed with warnings, {3} of {4} checks accounted for' -f $pass.Count, $results.Count, $warn.Count, $cov.Accounted, $cov.OnDisk
  } else {
    'RESULT: PASS ({0} green, {1} warn) with {2} UNWIRED gate(s) - coverage is not complete' -f $pass.Count, $warn.Count, $cov.Unaccounted.Count
  }
} else {
  'RESULT: FAIL - {0} fail, {1} errored, {2} missing, {3} unwired ({4} green, {5} warn)' -f $fail.Count, $err.Count, $miss.Count, $cov.Unaccounted.Count, $pass.Count, $warn.Count
  $fail + $err + $miss | ForEach-Object { '   ' + $_.Status + ' ' + $_.Gate + ' :: ' + $_.Detail }
  if ($cov.Unaccounted.Count -gt 0) {
    $cov.Unaccounted | ForEach-Object { '   UNWIRED ' + $_ + ' :: not in the suite and not explained' }
  }
}
$warn | ForEach-Object { '   PASS-WARN ' + $_.Gate + ' :: ' + $_.Detail }
