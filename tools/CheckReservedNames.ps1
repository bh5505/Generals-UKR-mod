# CheckReservedNames.ps1 - no tool may define a function whose name collides with a built-in alias.
#
# WHY THIS EXISTS
#   AGENTS.md records this as a trap that has cost hours repeatedly: PowerShell resolves an alias BEFORE a
#   function, so a script that says
#
#       function Diff($a, $b) { $a - $b }
#
#   does not define Diff at all - `Diff` is an alias for Compare-Object, so the call silently runs
#   Compare-Object and returns a table instead of a number. The failure is not an error; it is a wrong answer
#   that looks like a plausible one. Two separate people lost evidence to this tonight, one of them on the
#   `Diff` name specifically.
#
#   The same class hit this project as `H` (Get-History), which produced 19 identical "DIFFERENT" verdicts
#   across 19 genuinely different files.
#
# WHAT IT CHECKS
#   Every `function <name>` in every .ps1 under tools\ is compared against the host's alias table. Any
#   collision is an ERROR, because the function will never run.
#
# WHAT IT DOES NOT CATCH
#   A name that is not an alias on THIS host but is on another (e.g. a different PowerShell version). The
#   check therefore also warns on ANY single-letter function name, since that is where the whole class lives.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckReservedNames.ps1
#   ... -SelfTest
param(
  [string]$Dir = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Dir) { $Dir = Join-Path $root 'tools' }

function Find-Definitions {
  param([string]$Text)
  # `function Name(` or `function Name {` or `function Name` followed by a body on the next line.
  # Deliberately NOT matching `function S-Poly` as name `S`: the name runs to the first whitespace or '('.
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($m in [regex]::Matches($Text, '(?m)^\s*function\s+([A-Za-z_][A-Za-z0-9_\-]*)\s*[\({ ]')) {
    $out.Add($m.Groups[1].Value)
  }
  return $out
}

function Invoke-Scan {
  param([string]$Path)
  $aliases = @{}
  foreach ($a in (Get-Alias)) { $aliases[$a.Name.ToLowerInvariant()] = $a.Definition }
  $errors = New-Object System.Collections.Generic.List[string]
  $warns  = New-Object System.Collections.Generic.List[string]
  $files = @(Get-ChildItem -LiteralPath $Path -Filter '*.ps1' -File -ErrorAction SilentlyContinue)
  foreach ($f in $files) {
    $text = [System.IO.File]::ReadAllText($f.FullName)
    foreach ($name in (Find-Definitions -Text $text)) {
      $lower = $name.ToLowerInvariant()
      if ($aliases.ContainsKey($lower)) {
        $errors.Add(('{0}: function {1} collides with the alias {1} -> {2}; the function will NEVER run' -f $f.Name, $name, $aliases[$lower]))
      } elseif ($name.Length -eq 1) {
        $warns.Add(('{0}: single-letter function {1} - this is the name shape that caused the H/Get-History incident; rename it' -f $f.Name, $name))
      }
    }
  }
  ''
  '=== CheckReservedNames summary ==='
  '   files scanned : ' + $files.Count
  '   alias names   : ' + $aliases.Count
  '   ERRORS        : ' + $errors.Count
  '   warnings      : ' + $warns.Count
  $errors | ForEach-Object { '   ERROR   ' + $_ }
  $warns  | ForEach-Object { '   WARN    ' + $_ }
  ''
  if ($errors.Count -gt 0) { 'RESULT: FAIL - ' + $errors.Count + ' function name(s) shadowed by a built-in alias'; exit 1 }
  'RESULT: PASS - no function shadows a built-in alias'
}

if ($SelfTest) {
  $tmp = Join-Path $env:TEMP ('resv-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  $cases = 0
  $bad = New-Object System.Collections.Generic.List[string]
  try {
    # CASE 1: a file defining `Diff` must be caught (Diff IS an alias for Compare-Object)
    $f1 = Join-Path $tmp 'collide.ps1'
    [IO.File]::WriteAllText($f1, "function Diff(`$a, `$b) { `$a - `$b }`r`n")
    $defs = @(Find-Definitions -Text ([IO.File]::ReadAllText($f1)))
    if ($defs.Count -eq 1 -and $defs[0] -eq 'Diff') { $cases++ } else { $bad.Add('CASE 1 did not find the Diff definition (got: ' + ($defs -join ',') + ')') }
    $isAlias = @(Get-Alias -Name 'Diff' -ErrorAction SilentlyContinue).Count -gt 0
    if ($isAlias) { $cases++ } else { $bad.Add('CASE 2 Diff is not an alias on this host - the trap cannot be demonstrated') }

    # CASE 3: a hyphenated name must NOT be split into a single letter (the false positive I made myself)
    $f3 = Join-Path $tmp 'hyphen.ps1'
    [IO.File]::WriteAllText($f3, "function S-Poly(`$cv) { }`r`nfunction S-Rect(`$cv) { }`r`n")
    $defs3 = Find-Definitions -Text ([IO.File]::ReadAllText($f3))
    if ($defs3.Count -eq 2 -and $defs3 -notcontains 'S') { $cases++ }
    else { $bad.Add('CASE 3 hyphenated names were mis-parsed: ' + ($defs3 -join ', ')) }

    # CASE 4: a clean, well-named file must produce no definitions that are aliases
    $f4 = Join-Path $tmp 'clean.ps1'
    [IO.File]::WriteAllText($f4, "function Get-UkraineArmy($p) { }`r`nfunction Invoke-MinimapCensus(`$p) { }`r`n")
    $defs4 = Find-Definitions -Text ([IO.File]::ReadAllText($f4))
    $hits = @($defs4 | Where-Object { @(Get-Alias -Name $_ -ErrorAction SilentlyContinue).Count -gt 0 })
    if ($hits.Count -eq 0) { $cases++ } else { $bad.Add('CASE 4 false positive on clean names: ' + ($hits -join ', ')) }
  }
  finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }

  '   self-test cases passed: ' + $cases + ' / 4'
  foreach ($b in $bad) { '   SELFTEST FAIL: ' + $b }
  if ($bad.Count -gt 0) { 'RESULT: FAIL - self-test did not fire'; exit 1 }
  'RESULT: PASS - self-test: alias collisions fire, hyphenated names do not'
  exit 0
}

Invoke-Scan -Path $Dir
