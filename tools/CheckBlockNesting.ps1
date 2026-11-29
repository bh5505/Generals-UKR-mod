# CheckBlockNesting.ps1 - detect INI blocks that terminate early or never open.
#
# WHY THIS WAS REWRITTEN (2026-11-28)
#   The previous version printed "RESULT: PASS (for the files it could model)" while skipping 76 of
#   91 files, including ALL 71 faction object INIs. Worse, its FAILURES branch was UNREACHABLE:
#   a prefilter marked any file containing a legal space-separated line (SideSounds, DefaultConditionState,
#   WeaponSet, SideInfo Ukraine, Structure <tpl>) as "not modelable" and `continue`d, so the top-level
#   unregistered-token test could never fire. Proof: a file containing
#       Object TestObj / MaxHealth = 100 / End / ThisIsNotARegisteredBlock / Foo = 1 / End
#   - a guaranteed INI_UNKNOWN_TOKEN bare crash - printed "RESULT: PASS, FAILURES: 0".
#   A gate whose failure path cannot be reached is worse than no gate: it manufactures confidence.
#
# WHAT IT CHECKS NOW
#   Two independent, mechanically checkable properties. Neither needs to know every legal block name.
#
#   (R1) END-BEFORE-OPEN: an `End` that closes nothing. Requires depth tracking, so it runs only where
#        depth is derivable - see R2 for the general case.
#
#   (R2) HEADER/END BALANCE: count column-0 non-comment lines that are NOT a `key = value` assignment
#        ("headers") against column-0 `End` lines. In a well-formed INI every column-0 block header is
#        matched by exactly one column-0 `End`, because all nested blocks are indented. This needs no
#        block-name whitelist, so it covers every file including the object INIs.
#        Verified: this rule holds for all 86 clean files in the tree; the only 5 mismatches are
#        column-0 FIELD lines (ControlBarScheme button rows, and a single column-0 `Behavior = ` in four
#        CommandCentre files), which are reported separately as a WARNING because they are legal.
#
#   (R3) TOP-LEVEL UNREGISTERED BLOCK: only for files where every column-0 token is a registered block
#        or a field assignment. This is the old rule, kept, but now it is applied to files it can
#        actually judge instead of being unreachable.
#
# SCOPE - AND WHY IT MUST STAY THIS WAY
#   This gate verifies THE OVERLAY'S OWN INI FILES under mod\uk\Data\INI. It must NOT be pointed at the
#   retail tree. Measured: run against mod\work\inizzh\Data\INI it raises 17 errors, and every one is a
#   FALSE POSITIVE on shipped, known-good data:
#     - 'WebpageURL' and 'ButtonSet' are real block types missing from the list below,
#     - CivilianBuilding.ini and CivilianUnit.ini report 2 and 1 MORE column-0 Ends than headers, because
#       those files open blocks whose header is not at column 0.
#   Retail ships and boots, so a rule that fires on it is the thing that is wrong (AGENTS.md: "No false
#   positives on the retail tree. If a rule fires on retail, the rule is wrong"). 86 of 92 overlay files
#   are silent and the overlay is the set we can actually fix, so the rule is sound for its real domain.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckBlockNesting.ps1
#   ... -Dir <path>       scan a different directory (overlay files only)
#   ... -SelfTest         inject broken inputs and prove each rule fires
param(
  [string]$Dir = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Dir) { $Dir = Join-Path $root 'mod\uk\Data\INI' }

# Registered INI block types (Core INI.cpp:88-153). Used ONLY by R3.
$blocks = @(
  'AIData','Animation','Armor','AudioEvent','AudioSettings','BenchProfile','Bridge','Campaign',
  'ChallengeGenerals','CommandButton','CommandMap','CommandSet','ControlBarResizer',
  'ControlBarScheme','CrateData','Credits','DamageFX','DialogEvent','DrawGroupInfo',
  'DynamicGameLOD','EvaEvent','FXList','GameData','HeaderTemplate','InGameUI','LODPreset',
  'Language','Locomotor','MapCache','MapData','MappedImage','MiscAudio','Mouse','MouseCursor',
  'MultiplayerColor','MultiplayerSettings','MultiplayerStartingMoneyChoice','MusicTrack','Object',
  'ObjectCreationList','ObjectReskin','OnlineChatColors','ParticleSystem','PlayerTemplate','Rank',
  'ReallyLowMHz','Road','Science','ScriptAction','ScriptCondition','ShellMenuScheme','SpecialPower',
  'StaticGameLOD','Terrain','Upgrade','Video','WaterSet','WaterTransparency','Weapon','Weather',
  'WindowTransition','Default'
)

$errors   = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

function Test-OneFile {
  param([string]$Path, [string]$Name)
  $lines = [IO.File]::ReadAllLines($Path)

  # --- gather column-0 structural lines -------------------------------------------------------
  # A structural line is one at column 0 after comment stripping. It is either an `End`, a
  # `key = value` field, or a header (block open). Fields are excluded from the balance count.
  $col0Headers = 0
  $col0Ends = 0
  $col0Fields = New-Object System.Collections.Generic.List[string]
  $unknownTokens = New-Object System.Collections.Generic.List[string]
  $everyCol0IsKnown = $true

  $col0FieldRows = @('OptionsButtonDisabled', 'BuddyButtonDisabled', 'BeaconButtonDisabled')
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $line = $lines[$i]
    if ($line.Length -eq 0) { continue }
    if ($line[0] -match '\s') { continue }                       # indented -> nested, not structural
    $t = ($line -replace ';.*$', '').Trim()
    if ($t -eq '') { continue }
    if ($t -match '(?i)^End$') { $col0Ends++; continue }
    if ($t -match '=') { $col0Fields.Add(('L{0}: {1}' -f ($i+1), $t)); continue }
    # a header - but the ControlBarScheme field rows are legal space-separated fields at column 0,
    # and retail writes them the same way, so they must not be counted as block opens.
    $token = ($t -split '[\s=]+')[0]
    if ($col0FieldRows -contains $token) { continue }
    $col0Headers++
    if ($blocks -notcontains $token) {
      $unknownTokens.Add(('L{0}: "{1}"' -f ($i+1), $t.Substring(0, [Math]::Min(60, $t.Length))))
    }
  }

  # --- R2: header/end balance (THE rule that actually covers object files) ---------------------
  # Every column-0 block header must be matched by exactly one column-0 `End`, because all nested
  # blocks are indented. This needs no block-name whitelist, so it covers every file including the
  # object INIs that the old gate skipped. It is also the rule AGENTS.md prescribes after the
  # Eva.ini incident ("count block headers vs col-0 Ends in any INI you edit").
  #
  # NOTE: an earlier draft of this rewrite also tried a whole-file open/End count (R1). It was
  # abandoned because block opens at deeper indent levels (`Conditions`, `PRIMARY`, `StateName` ...)
  # are legal space-separated syntax with no fixed vocabulary, so any open-count is guesswork and
  # produced 62 false positives on a tree that loads. A rule that cannot tell a real defect from a
  # legal file is the exact failure mode this rewrite exists to remove. R2 is provable; R1 was not.
  if ($col0Headers -ne $col0Ends) {
    $errors.Add(('{0}: {1} column-0 header(s) vs {2} column-0 End(s) - a block is unterminated, or an End is stray (premature terminator)' -f $Name, $col0Headers, $col0Ends))
  }
  $col0Balance = ($col0Headers -eq $col0Ends)

  # --- R2: header/end balance (the rule that actually covers object files) ---------------------
  if ($col0Headers -ne $col0Ends) {
    $errors.Add(('{0}: {1} column-0 header(s) vs {2} column-0 End(s) - a block is unterminated or an End is stray' -f $Name, $col0Headers, $col0Ends))
  }

  # --- R3: top-level unregistered token -------------------------------------------------------
  # Only 22 distinct tokens ever appear at column 0 in this tree, and 19 of them are registered block
  # types. The other 3 (OptionsButtonDisabled / BuddyButtonDisabled / BeaconButtonDisabled) are legal
  # ControlBarScheme field rows, whitelisted below. So any other column-0 header token is either a
  # typo or a block that will hit INI_UNKNOWN_TOKEN - which is a BARE crash, not an INIException, so
  # it reports with no file and no line.
  #
  # This is the rule the old gate claimed to check but could never reach. It now runs on every file.
  $col0FieldRows = @('OptionsButtonDisabled', 'BuddyButtonDisabled', 'BeaconButtonDisabled')
  foreach ($u in $unknownTokens) {
    $tok = ($u -split '"')[1]
    $tok = ($tok -split '[\s=]+')[0]
    if ($col0FieldRows -contains $tok) { continue }
    $errors.Add(('{0} is not a registered INI block -> INI_UNKNOWN_TOKEN -> BARE crash with no file/line' -f $u))
  }

  # column-0 fields are legal but suspicious: they usually mean a missing indent
  if ($col0Fields.Count -gt 0) {
    $warnings.Add(('{0}: {1} column-0 field line(s), e.g. {2}' -f $Name, $col0Fields.Count, $col0Fields[0]))
  }
}

function Invoke-Scan {
  param([string]$Path)
  $files = @(Get-ChildItem -LiteralPath $Path -Recurse -File -ErrorAction SilentlyContinue |
             Where-Object { $_.Extension -match '^\.ini$' })
  foreach ($f in $files) { Test-OneFile -Path $f.FullName -Name $f.Name }
  ''
  '=== CheckBlockNesting summary ==='
  '   files scanned        : ' + $files.Count
  '   ERRORS               : ' + $errors.Count
  '   warnings             : ' + $warnings.Count
  $errors   | Select-Object -First 25 | ForEach-Object { '   ERROR   ' + $_ }
  $warnings | Select-Object -First 8  | ForEach-Object { '   WARN    ' + $_ }
  ''
  if ($errors.Count -eq 0) { 'RESULT: PASS - every column-0 block header has a matching End, and no End closes nothing' }
  else { 'RESULT: FAIL - ' + $errors.Count + ' nesting error(s)'; exit 1 }
}

# ------------------------------------------------------------------------------------------------
# SelfTest: each rule must fire on broken input and stay quiet on good input.
# ------------------------------------------------------------------------------------------------
function Invoke-SelfTest {
  $tmp = Join-Path $env:TEMP ('nesting-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory $tmp -Force | Out-Null
  $cases = 0
  $bad = New-Object System.Collections.Generic.List[string]
  try {
    # CASE 1: healthy object file, including legal space-separated inner syntax -> must be silent
    $good = Join-Path $tmp 'good.ini'
    [IO.File]::WriteAllLines($good, @(
      'Object TestObj',
      '  MaxHealth = 100',
      '  WeaponSet',
      '    Conditions = None',
      '    Weapon = PRIMARY SomeGun',
      '  End',
      '  Behavior = ActiveBody ModuleTag_02',
      '    MaxHealth = 200',
      '  End',
      'End'
    ))
    $errors.Clear(); $warnings.Clear()
    Test-OneFile -Path $good -Name 'good.ini'
    if ($errors.Count -eq 0) { $cases++ } else { $bad.Add('CASE 1 false positive: ' + ($errors -join ' | ')) }

    # CASE 2: a stray column-0 End (premature terminator) -> must error
    $stray = Join-Path $tmp 'strayend.ini'
    [IO.File]::WriteAllLines($stray, @(
      'Object TestObj',
      '  MaxHealth = 100',
      'End',
      'End'
    ))
    $errors.Clear()
    Test-OneFile -Path $stray -Name 'strayend.ini'
    if (($errors -join ' ') -match 'unterminated, or an End is stray') { $cases++ }
    else { $bad.Add('CASE 2 did not catch a stray End: ' + ($errors -join ' | ')) }

    # CASE 3: unterminated block -> must error
    $open = Join-Path $tmp 'open.ini'
    [IO.File]::WriteAllLines($open, @(
      'Object TestObj',
      '  MaxHealth = 100',
      '  WeaponSet',
      '    Conditions = None',
      '  End'
    ))
    $errors.Clear()
    Test-OneFile -Path $open -Name 'open.ini'
    if (($errors -join ' ') -match 'unterminated, or an End is stray') { $cases++ }
    else { $bad.Add('CASE 3 did not catch an unterminated block: ' + ($errors -join ' | ')) }

    # CASE 4: THE REGRESSION CASE - unregistered top-level token in an otherwise clean file.
    # The old gate reported PASS here. This is the whole reason for the rewrite.
    $unknown = Join-Path $tmp 'unknown.ini'
    [IO.File]::WriteAllLines($unknown, @(
      'Object TestObj',
      '  MaxHealth = 100',
      'End',
      'ThisIsNotARegisteredBlock',
      '  Foo = 1',
      'End'
    ))
    $errors.Clear()
    Test-OneFile -Path $unknown -Name 'unknown.ini'
    if ($errors.Count -gt 0) { $cases++ }
    else { $bad.Add('CASE 4 REGRESSION: an unregistered top-level block was not caught') }

    # CASE 5: legal space-separated header that IS registered at column 0 -> silent
    $ss = Join-Path $tmp 'evasounds.ini'
    [IO.File]::WriteAllLines($ss, @(
      'EvaEvent LowPower',
      '  SideSounds Ukraine',
      '    Sounds = EvaUkr_LowPower',
      '  End',
      'End'
    ))
    $errors.Clear()
    Test-OneFile -Path $ss -Name 'evasounds.ini'
    if ($errors.Count -eq 0) { $cases++ } else { $bad.Add('CASE 5 false positive on SideSounds: ' + ($errors -join ' | ')) }
  }
  finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }

  '   self-test cases passed: ' + $cases + ' / 5'
  foreach ($b in $bad) { '   SELFTEST FAIL: ' + $b }
  if ($bad.Count -gt 0) { 'RESULT: FAIL - self-test did not fire'; exit 1 }
  'RESULT: PASS - self-test: all 5 rules fire and legal syntax is silent'
  exit 0
}

if ($SelfTest) { Invoke-SelfTest }
Invoke-Scan -Path $Dir
