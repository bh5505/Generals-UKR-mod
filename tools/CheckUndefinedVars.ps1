# CheckUndefinedVars.ps1 - catch a variable used BEFORE it is assigned, in the UI art tools.
#
# WHY THIS GATE EXISTS (2026-11-27):
#   BuildUkrPortraits.ps1 drew the Bober drone portrait with four arms. The arm length was in a
#   variable, $armLen, assigned a few lines FURTHER DOWN in a different branch. PowerShell does not
#   warn, does not error, and does not fail a pipeline on an undefined variable - it substitutes
#   $null. So every arm coordinate evaluated to $cx, the arms had zero length, and the airframe
#   rendered as four floating prop rings around an empty box.
#
#   The script exited 0. The metrics printed. The INI was valid. Only the PICTURE showed it, and only
#   because someone looked at it. That is the exact failure mode this project keeps paying for, so it
#   gets a static check.
#
# METHOD (deliberately simple and conservative):
#   For each function body, scan token by token. A "read" is an occurrence of $v NOT immediately
#   followed by an assignment operator. An "assignment" is an occurrence of $v followed by = += -= *=
#   or preceded by a comma in a multi-assign, or introduced by `foreach ($v in` / `for ($v =`.
#   Flag a function where the FIRST read line is before the FIRST assignment line.
#   Parameters and PowerShell automatics are exempt. Only same-function ordering is judged, so a
#   variable legitimately set by the caller is never flagged.
param(
  [string[]]$Files = @(
    'C:\Users\libby\Default Project\tools\BuildUkrPortraits.ps1',
    'C:\Users\libby\Default Project\tools\UiCameo.ps1',
    'C:\Users\libby\Default Project\tools\UkrSubjects60.ps1',
    'C:\Users\libby\Default Project\tools\UiArt.ps1'
  )
)
$ErrorActionPreference = 'Stop'

$builtin = @(
  'true','false','null','_','this','args','input','matches','error','host','home',
  'PSItem','PSBoundParameters','MyInvocation','PSScriptRoot','PSCommandPath','LASTEXITCODE'
)
$fails = New-Object System.Collections.Generic.List[string]
$filesScanned = 0; $funcsScanned = 0

foreach ($path in $Files) {
  if (-not (Test-Path $path)) { continue }
  $filesScanned++
  $lines = [System.IO.File]::ReadAllLines($path)
  $name = Split-Path $path -Leaf

    for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -notmatch '^\s*function\s+([A-Za-z_]\w*)\s*(\(|\{)') { continue }
    $fn = $matches[1]; $start = $i
    # A NESTED function (indented, e.g. UiArt.ps1 USegDigit's `Seg`) legitimately reads its parent's
    # variables. Skip anything indented past column 0 that is not itself at the top level.
    if ($lines[$i] -match '^\s+\S') { continue }
    # A ONE-LINE function (`function UA([int]$argb) { return ... }`) balances its own braces, so a
    # naive "accumulate depth until it returns to 0" scan would run straight past it and latch onto
    # the NEXT function's opening brace - reporting the wrong body under the wrong name. Detect the
    # single-line case first.
    $lineCode = $lines[$i] -replace "'[^']*'", "''" -replace '"[^"]*"', '""'
    $lineCode = $lineCode -replace '#.*$', ''
    $lineOpen = ([regex]::Matches($lineCode, '\{')).Count
    $lineClose = ([regex]::Matches($lineCode, '\}')).Count
    if ($lineOpen -gt 0 -and $lineOpen -eq $lineClose) { continue }   # complete on one line
    $depth = 0; $end = $i; $seen = $false
    for ($j = $i; $j -lt $lines.Count; $j++) {
      $code = $lines[$j] -replace "'[^']*'", "''" -replace '"[^"]*"', '""'
      $code = $code -replace '#.*$', ''
      $depth += ([regex]::Matches($code, '\{')).Count
      $depth -= ([regex]::Matches($code, '\}')).Count
      if ($depth -gt 0) { $seen = $true }
      if ($seen -and $depth -le 0) { $end = $j; break }
    }
    if (-not $seen) { continue }
    $funcsScanned++

    # exempt: parameters declared in the signature (or a param() block near the top).
    # NOTE: a function body can itself contain a nested `function Seg(...)` whose own parameters are
    # read inside the outer body. Those parameters must be exempt too, hence the per-line check.
    $exempt = @{}
    if ($lines[$start] -match '\(([^)]*)\)') {
      foreach ($m in [regex]::Matches($matches[1], '\$([A-Za-z_]\w*)')) { $exempt[$m.Groups[1].Value] = $true }
    }
    for ($j = $start; $j -le [Math]::Min($start + 8, $end); $j++) {
      if ($lines[$j] -match '^\s*param\b') {
        for ($k = $j; $k -le [Math]::Min($j + 14, $end); $k++) {
          foreach ($m in [regex]::Matches($lines[$k], '\$([A-Za-z_]\w*)')) { $exempt[$m.Groups[1].Value] = $true }
          if ($lines[$k] -match '^\s*\)') { break }
        }
      }
    }

    $firstRead = @{}; $firstAssign = @{}
    for ($j = $start + 1; $j -le $end; $j++) {
      $code = $lines[$j] -replace "'[^']*'", "''" -replace '"[^"]*"', '""'
      $code = $code -replace '#.*$', ''
      if ($code -notmatch '\$') { continue }
      # a nested function declaration's parameters are not reads in this scope
      if ($code -match '^\s*function\s+[A-Za-z_]\w*\s*\(') {
        $innerSig = [regex]::Match($code, '\(([^)]*)\)')
        if ($innerSig.Success) {
          foreach ($m in [regex]::Matches($innerSig.Groups[1].Value, '\$([A-Za-z_]\w*)')) { $exempt[$m.Groups[1].Value] = $true }
        }
        continue
      }
      # assignment occurrences: $v = , $v += , foreach ($v in, for ($v =
      foreach ($m in [regex]::Matches($code, '\$([A-Za-z_]\w*)\s*(?:\+|-|\*|/)?=(?!=)')) {
        if (-not $firstAssign.ContainsKey($m.Groups[1].Value)) { $firstAssign[$m.Groups[1].Value] = $j + 1 }
      }
      foreach ($m in [regex]::Matches($code, 'foreach\s*\(\s*\$([A-Za-z_]\w*)\s+in\b')) {
        if (-not $firstAssign.ContainsKey($m.Groups[1].Value)) { $firstAssign[$m.Groups[1].Value] = $j + 1 }
      }
      # reads: every $v not part of an assignment
      foreach ($m in [regex]::Matches($code, '\$([A-Za-z_]\w*)')) {
        $v = $m.Groups[1].Value
        $after = $code.Substring($m.Index + $m.Length)
        if ($after -match '^\s*(?:\+|-|\*|/)?=(?!=)') { continue }
        if (-not $firstRead.ContainsKey($v)) { $firstRead[$v] = $j + 1 }
      }
    }
    foreach ($v in $firstRead.Keys) {
      if ($exempt.ContainsKey($v) -or $builtin -contains $v -or $v -eq 'script' -or $v -eq 'global' -or $v -eq 'env') { continue }
      if ($firstAssign.ContainsKey($v) -and $firstAssign[$v] -le $firstRead[$v]) { continue }
      $fails.Add(('{0}:{1}  {2}()  ${3} is read at line {1} but only assigned at line {4}' -f `
        $name, $firstRead[$v], $fn, $v, $(if ($firstAssign.ContainsKey($v)) { $firstAssign[$v] } else { 'never, in this function' })))
    }
  }
}

'=== CheckUndefinedVars summary ==='
"files scanned  : $filesScanned"
"functions      : $funcsScanned"
"problems       : $($fails.Count)"
if ($fails.Count -eq 0) { 'RESULT: PASS - no variable is read before it is assigned' }
else { $fails | ForEach-Object { '  ' + $_ }; ''; 'RESULT: FAIL'; exit 1 }
