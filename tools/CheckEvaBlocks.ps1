# CheckEvaBlocks.ps1 - detect the Eva.ini defect class that kept the mod from booting.
#
# THE BUG (found 2026-11-27, causally proven):
#   In Data\INI\Eva.ini an UNINDENTED `End` was inserted in the middle of each EvaEvent,
#   immediately after the first (Ukrainian) SideSounds group and BEFORE a second
#   (Ukrainian->GLA fallback) group. Example, LowPower:
#
#       EvaEvent LowPower
#         ... SideSounds Side=America ... End
#         ... SideSounds Side=Ukraine Sounds=EvaUkr_LowPower ... End
#       End                      <-- WRONG: closes the EvaEvent here
#         SideSounds             <-- now parsed at TOP LEVEL
#           Side = Ukraine
#           Sounds = EvaGLA_LowPower
#         End
#
#   Effect: every duplicate-fallback SideSounds block is parsed OUTSIDE any EvaEvent, i.e.
#   at INI top level, where `SideSounds` is not a registered block. The release build's
#   parser does not raise on that (asserts compiled out), and the resulting EvaCheckInfo /
#   side-sound table state crashes the client immediately after the shell loads.
#   Result: "Uncaught Exception during initialization" with no file/line, 12 static gates
#   green. Removing the 42 premature `End` lines took the tree from CRASHED 3/3 to BOOTED 3/3.
#
# This gate flags any EvaEvent whose body is terminated before further SideSounds follow.
param(
  [string]$File = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Eva.ini'
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $File)) { 'RESULT: SKIP (no Eva.ini)'; exit 0 }

$lines = [IO.File]::ReadAllLines($File)
$problems = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  # A terminator at column 0 means "end of this EvaEvent".
  if ($lines[$i] -match '^End\s*$') {
    $j = $i + 1
    while ($j -lt $lines.Count -and $lines[$j].Trim() -eq '') { $j++ }
    if ($j -lt $lines.Count -and $lines[$j].Trim() -match '^SideSounds') {
      $problems++
      if ($problems -le 20) {
        Write-Host ("  PREMATURE End at line {0}: EvaEvent closed before SideSounds at line {1}" -f ($i + 1), ($j + 1))
      }
    }
  }
}
if ($problems -gt 0) {
  Write-Host "  $problems premature column-0 'End' line(s) inside EvaEvents"
  'RESULT: FAIL (Eva.ini prematurely terminates EvaEvents)'
  exit 1
}
'RESULT: PASS (no premature EvaEvent terminators)'
