# CheckPolyArgs.ps1 - static guard against the PowerShell comma-precedence trap.
#
#   @($a - $b * 0.3, $c)
# parses as
#   $a - ($b * 0.3, $c)
# which throws "Method invocation failed because [System.Object[]] does not contain a method
# named 'op_Multiply'" at runtime, on the first icon that reaches that line. It cost a build
# cycle in this project, so it is now mechanised.
#
# Rule enforced: inside any '@( ... )' array literal, every element that contains an operator
# must itself start with '(' - or be a plain literal / variable / function call.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\CheckPolyArgs.ps1
param(
  [string[]]$Files = @(
    'C:\Users\libby\Default Project\tools\UiScienceArt.ps1',
    'C:\Users\libby\Default Project\tools\UiScienceSubjects.ps1',
    'C:\Users\libby\Default Project\tools\UiScienceIcons.ps1'
  )
)
$ErrorActionPreference = 'Stop'
$bad = 0

function SplitTop([string]$s) {
  $out = New-Object System.Collections.Generic.List[string]
  $depth = 0
  $cur = New-Object System.Text.StringBuilder
  foreach ($ch in $s.ToCharArray()) {
    switch ($ch) {
      '(' { $depth++; [void]$cur.Append($ch) }
      ')' { $depth--; [void]$cur.Append($ch) }
      '[' { $depth++; [void]$cur.Append($ch) }
      ']' { $depth--; [void]$cur.Append($ch) }
      '{' { $depth++; [void]$cur.Append($ch) }
      '}' { $depth--; [void]$cur.Append($ch) }
      ',' {
        if ($depth -eq 0) { $out.Add($cur.ToString()); [void]$cur.Clear() } else { [void]$cur.Append($ch) }
      }
      default { [void]$cur.Append($ch) }
    }
  }
  $out.Add($cur.ToString())
  return $out
}

foreach ($f in $Files) {
  if (-not (Test-Path $f)) { "SKIP (not found): $f"; continue }
  $text = [System.IO.File]::ReadAllText($f)
  $pos = 0
  $line = 1
  while ($true) {
    $hit = $text.IndexOf('@(', $pos)
    if ($hit -lt 0) { break }
    # ignore '@(' that is part of an here-string or a comment on the same line
    $ls = $text.LastIndexOf("`n", $hit)
    if ($ls -lt 0) { $ls = 0 }
    $lineText = $text.Substring($ls, $hit - $ls)
    if ($lineText.TrimStart().StartsWith('#')) { $pos = $hit + 2; continue }
    $depth = 1
    $j = $hit + 2
    while ($depth -gt 0 -and $j -lt $text.Length) {
      $ch = $text[$j]
      if ($ch -eq '(') { $depth++ } elseif ($ch -eq ')') { $depth-- }
      $j++
    }
    $inner = $text.Substring($hit + 2, ($j - 1) - ($hit + 2))
    $lno = ([regex]::Matches($text.Substring(0, $hit), "`n")).Count + 1
    foreach ($el in (SplitTop $inner)) {
      $t = $el.Trim()
      if ($t.Length -eq 0) { continue }
      if ($t.StartsWith('(') -or $t.StartsWith('"') -or $t.StartsWith("'") -or $t.StartsWith('$')) {
        # a bare $var is fine; a bare $var with an operator is not
        if ($t.StartsWith('$') -and ($t -match '[\+\-\*/%]')) {
          $nm = ($t -split '[\+\-\*/%]')[0].Trim()
          if ($t.Length -gt $nm.Length) {
            "BAD  $([System.IO.Path]::GetFileName($f)):$lno  element needs its own parentheses: $t"
            $bad++
          }
        }
        continue
      }
      if ($t -match '^[0-9\.]+$') { continue }
      # a single leading unary minus is safe: @(-$ax, $ax) parses as two elements
      if ($t -match '^-[\$0-9\(]' -and ($t -notmatch '[\+\*/%]') -and (([regex]::Matches($t, '-')).Count -eq 1)) { continue }
      if ($t -match '[\+\-\*/%]') {
        "BAD  $([System.IO.Path]::GetFileName($f)):$lno  element needs its own parentheses: $t"
        $bad++
      }
    }
    $pos = $j
  }
}

if ($bad -eq 0) { 'RESULT: PASS - no unparenthesised array element'; exit 0 }
"RESULT: $bad BAD ELEMENT(S)"
exit 1
