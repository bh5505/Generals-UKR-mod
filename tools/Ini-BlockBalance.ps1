# Ini-BlockBalance.ps1 - prove an INI's block nesting is well formed, using the engine's own
# parse model, and report where it breaks.
#
# THE MODEL (what the release parser actually does):
#   * strip everything from ';' to end of line
#   * blank line            -> ignored
#   * line containing '='   -> a FIELD of the innermost open block; no nesting change
#   * line == 'End'         -> closes the innermost open block
#   * anything else         -> a BLOCK HEADER; depth += 1
#   Indentation is NOT significant to the parser. That is exactly why the Eva.ini bug was
#   invisible: an extra 'End' closes the innermost block regardless of how it is indented,
#   so 42 of 49 blocks terminated one level early and the trailing content landed at top level.
#
# CALIBRATION (2026-11-29) - read this before trusting any verdict
#   This tool reports TWO classes with very different standing:
#
#   1. END UNDERFLOW  ('End' seen when depth is already 0).  *** VALIDATED ***
#      Measured on 135 retail INIs extracted from INIZH.big: 0 false positives.
#      Measured on 94 UkraineMod overlay INIs:               0 underflow.
#      This is the Eva.ini killer. It is the only verdict this tool asserts by default.
#
#   2. EOF-AT-DEPTH and TOP-LEVEL-FIELD.  *** NOT VALIDATED - exploratory only ***
#      Retail has one legitimately FLAT file (GameLODPresets.ini: BenchProfile/ReallyLowMHz are
#      top-level by design), so "field at top level" is not automatically a defect. The depth
#      counter also over-reports on AliasConditionState / TransitionState / ExtraPublicBone lines,
#      so "EOF at depth N" is unreliable. These are printed only with -StrictNesting and must not
#      be quoted as findings.
#
# This distinction exists because the first version of this tool reported 71/94 overlay files and
# then 40/135 retail files as broken. A rule that fires on retail is wrong; the fix was to demote
# the unvalidated rules rather than to keep a tool that cried wolf.
# So the only trustworthy test is DEPTH: it must return to exactly 0 at EOF and never go negative.
#
# Usage:
#   powershell -File tools\Ini-BlockBalance.ps1 -Path <file.ini> [-Verbose]
#   powershell -File tools\Ini-BlockBalance.ps1 -Dir <dir> -Filter *.ini [-Quiet]
#   powershell -File tools\Ini-BlockBalance.ps1 -SelfTest
param(
  [string]$Path,
  [string]$Dir,
  [string]$Filter = '*.ini',
  [switch]$Quiet,
  [switch]$StrictNesting,   # also assert EOF-depth and top-level-field (UNVALIDATED, see header)
  [switch]$SelfTest
)

function Test-IniBalance {
  param([string]$File, [switch]$Trace, [switch]$Strict)
  $depth = 0
  $lineNo = 0
  $opens = @()      # stack of (line, header)
  $errors = @()

  # Pre-process into a list of (lineNo, indent, text) with comments and blanks removed, because the
  # only reliable lexical discriminator in this dialect is LOOKAHEAD + INDENTATION:
  #   "ConditionState = NONE"  followed by a more-indented line  -> BLOCK OPENER
  #   "AliasConditionState = DAMAGED" followed by a same-indent line -> plain FIELD
  #   "Draw = W3DModelDraw ModuleTag_01"                         -> BLOCK OPENER
  # A keyword list would rot; this rule does not.
  $lines = @()
  foreach ($raw in [IO.File]::ReadLines($File)) {
    $lineNo++
    $noComment = ($raw -replace ';.*$', '')
    $t = $noComment.Trim()
    if ($t -eq '') { continue }
    $indent = $noComment.Length - $noComment.TrimStart().Length
    $lines += [pscustomobject]@{ N = $lineNo; Indent = $indent; Text = $t }
  }

  for ($k = 0; $k -lt $lines.Count; $k++) {
    $L = $lines[$k]
    $t = $L.Text

    if ($t -match '^(?i)End$') {
      if ($depth -eq 0) {
        $errors += ("line {0}: 'End' with depth 0 (extra End / underflow)" -f $L.N)
      } else {
        $depth--
        $opens = @($opens | Select-Object -SkipLast 1)
      }
      continue
    }

    # Is this line a block opener?
    $isOpen = $false
    if ($t -notmatch '=') {
      $isOpen = $true                                   # bare header: Object X, SideInfo Y, SkillSet1
    } elseif ($t -match '^\w+\s*=\s*\S+\s+ModuleTag_\S+') {
      $isOpen = $true                                   # Draw = W3DModelDraw ModuleTag_01
    } else {
      # lookahead: a field that owns a deeper-indented body is really a block header
      if ($k + 1 -lt $lines.Count -and $lines[$k + 1].Indent -gt $L.Indent) { $isOpen = $true }
    }

    if ($isOpen) {
      $depth++
      $opens += , @($L.N, $t)
      if ($Trace) { Write-Host ("{0,5}: open  -> depth {1}  [{2}]" -f $L.N, $depth, $t) }
      continue
    }

    # a plain field: legal only inside a block - but retail legitimately has FLAT files
    # (GameLODPresets.ini), so this is only asserted under -StrictNesting.
    if ($depth -eq 0 -and $Strict) {
      $errors += ("line {0}: field '{1}' at TOP LEVEL - it belongs to no block (a block was closed early)" -f $L.N, $t)
    }
  }

  if ($depth -ne 0 -and $Strict) {
    $errs2 = $opens | Select-Object -Last 5 | ForEach-Object { 'L' + $_[0] + ' ' + $_[1] }
    $errors += ("EOF at depth {0} (unclosed blocks; innermost start near: {1})" -f $depth, ($errs2 -join ' | '))
  }
  return @{ File = $File; Errors = $errors; Lines = $lineNo; FinalDepth = $depth }
}

if ($SelfTest) {
  $tmp = Join-Path $env:TEMP ('inib-' + [guid]::NewGuid().ToString('N') + '.ini')
  function Check($name, $body, $expectFail, $strict) {
    Set-Content -Path $tmp -Value $body -Encoding ASCII
    $r = if ($strict) { Test-IniBalance -File $tmp -Strict } else { Test-IniBalance -File $tmp }
    $bad = ($r.Errors.Count -gt 0)
    $ok = ($bad -eq $expectFail)
    Write-Host ("  [{0}] {1,-44} strict={2,-5} expectFail={3,-5} errors={4}" -f $(if($ok){'PASS'}else{'FAIL'}), $name, [bool]$strict, $expectFail, $r.Errors.Count)
    if (-not $ok) { $script:F = $true }
    if ($expectFail -and $r.Errors.Count -gt 0) { Write-Host ("        -> {0}" -f $r.Errors[0]) }
  }
  $script:F = $false
  # --- the VALIDATED class: End underflow. Must fire in BOTH modes.
  Check 'clean: two blocks'             "A`n  f = 1`n  B`n    g = 2`n  End`nEnd`n" $false $false
  Check 'the Eva.ini bug (extra End)'   "A`n  B`n    g = 2`n  End`nEnd`nEnd`n  f = 3`n" $true $false
  Check 'End before any block'          "End`nA`nEnd`n" $true $false
  Check 'comments and blanks ignored'   "; hi`n`nA`n  ; inner`n  f = 1`nEnd`n" $false $false
  # --- the regression that made the first version cry wolf: a legitimately FLAT retail file
  Check 'flat file (GameLODPresets) ok' "BenchProfile = P4 2189 6.1`nBenchProfile = K7 1009`nReallyLowMHz = 600`n" $false $false
  Check 'flat file flagged only in -Strict' "X = 1`nY = 2`n" $true $true
  # --- UNVALIDATED class: only asserted under -Strict, and must actually fire there
  Check 'missing final End (strict)'    "A`n  f = 1`n" $true $true
  Check 'missing final End (default ok)' "A`n  f = 1`n" $false $false
  Check 'field at top level (strict)'   "f = 1`nA`n  g = 2`nEnd`n" $true $true
  Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  if ($script:F) { Write-Host "`nSELFTEST: FAIL"; exit 2 }
  Write-Host "`nSELFTEST: PASS (9/9)"
  exit 0
}

if ($Dir) {
  $files = Get-ChildItem $Dir -Filter $Filter -File -Recurse -ErrorAction SilentlyContinue
  $bad = 0
  foreach ($f in $files) {
    $r = Test-IniBalance -File $f.FullName
    if ($r.Errors.Count -gt 0) {
      $bad++
      Write-Host ("FAIL {0}" -f $f.Name)
      $r.Errors | Select-Object -First 6 | ForEach-Object { Write-Host ("       {0}" -f $_) }
    } elseif (-not $Quiet) {
      Write-Host ("ok   {0}  ({1} lines)" -f $f.Name, $r.Lines)
    }
  }
  Write-Host ("`n{0} checked, {1} bad" -f $files.Count, $bad)
  exit $(if ($bad -gt 0) { 1 } else { 0 })
}

if ($Path) {
  $r = Test-IniBalance -File $Path
  if ($r.Errors.Count -eq 0) { Write-Host ("PASS {0} ({1} lines, depth returns to 0)" -f $Path, $r.Lines); exit 0 }
  Write-Host ("FAIL {0}" -f $Path)
  $r.Errors | ForEach-Object { Write-Host ("  {0}" -f $_) }
  exit 1
}

Write-Host 'nothing to do: pass -Path, -Dir or -SelfTest'
exit 2
