# EvaStructure.ps1 - exact structural audit of an Eva.ini against the engine's own parser rules.
#
# The Eva dialect has only two block openers, so this check is EXACT, not heuristic:
#   EvaEvent <name>   opens   (INI.cpp:113 -> INI::parseEvaEvent -> initFromINI)
#   SideSounds        opens   nested only (Eva.cpp:215 -> parseSideSoundsList -> initFromINI, :184)
#   End               closes  (INI::getEndToken, INI.h:268)
#
# THE CRITICAL SUBTLETY, which two earlier versions of this script got wrong:
#   initFromINI (INI.cpp:1517-1585) does NOT recurse into an unknown word. It looks the first word
#   up in the block's FieldParse table; if absent it does
#       DEBUG_CRASH(...);   // INI.cpp:1564-1568 -- a DEBUG_CRASH, NOT a throw
#   and simply reads the next line. So a second `EvaEvent` header encountered while an event is
#   still open is consumed as an *unknown field* and DISCARDED. It is not a block, and it does not
#   change depth. That is why a file can be perfectly balanced and still be badly wrong.
#
# Calibrated on ground truth (three distinct states):
#   retail Eva.ini   :  0 SideSounds at top level, 49/49 registered  -> OK      (known booting)
#   pre-fix  Eva.ini : 168 SideSounds at top level                   -> BARE crash (known crashing)
#   live HEAD        :  0 SideSounds at top level,  7/49 registered  -> silently corrupt
param(
  [Parameter(Mandatory=$true)][string]$Path
)
$ErrorActionPreference = 'Stop'
$L = [IO.File]::ReadAllLines($Path)

# Faithful simulation of INI::load over this dialect.
$i = 0
$registered = 0          # EvaEvent headers reached at TOP level (i.e. actually parsed as blocks)
$swallowed = 0           # EvaEvent headers met while inside a block (consumed as unknown fields)
$topSideSounds = 0       # SideSounds met at top level -> INI_UNKNOWN_TOKEN -> BARE crash
$firstBadSideSounds = 0
$evaTotal = 0
$ssTotal = 0
$endTotal = 0
$lostNames = New-Object System.Collections.Generic.List[string]

# total EvaEvent headers in the FILE (regardless of where they end up)
# NOTE: PowerShell variable names are case-INSENSITIVE, so a loop variable named $l silently
# aliases the array $L -- which made the counters read 0. Use $line.
$evaTotal = 0
foreach ($line in $L) {
  $tline = ($line -replace ';.*$', '').Trim()
  if ($tline -match '^EvaEvent\s') { $evaTotal++ }
}

while ($i -lt $L.Count) {
  $t = ($L[$i] -replace ';.*$', '').Trim()
  if ($t -eq '') { $i++; continue }
  $w = ($t -split '[\s=]+')[0]

  if ($w -ceq 'EvaEvent') {
    $registered++
    $i++
    $depth = 1
    # consume the event body exactly as initFromINI would
    while ($i -lt $L.Count -and $depth -gt 0) {
      $b = ($L[$i] -replace ';.*$', '').Trim()
      if ($b -eq '') { $i++; continue }
      $bw = ($b -split '[\s=]+')[0]
      if ($bw -ceq 'EvaEvent') {
        # unknown field inside a block: DEBUG_CRASH only, then discarded. Not a block.
        $swallowed++
        $lostNames.Add((($b -split '\s+')[1]))
      }
      elseif ($bw -ceq 'SideSounds') { $ssTotal++; $depth++ }
      elseif ($b -ceq 'End') { $endTotal++; $depth-- }
      $i++
    }
  }
  elseif ($w -ceq 'SideSounds') {
    # top level, and SideSounds is not in theTypeTable -> this is the fatal path
    $topSideSounds++
    if ($firstBadSideSounds -eq 0) { $firstBadSideSounds = $i + 1 }
    $i++
  }
  else {
    $i++
  }
}

"file                       : $Path"
"lines                      : $($L.Count)"
"EvaEvent headers in file   : $evaTotal"
"REGISTERED as blocks       : $registered   <- how many actually take effect"
"Swallowed as unknown field : $swallowed   <- DEBUG_CRASH only, silently discarded"
"SideSounds at TOP LEVEL    : $topSideSounds   <- must be 0"
if ($firstBadSideSounds -gt 0) { "first fatal top-level SideSounds at line: $firstBadSideSounds" }
''
if ($lostNames.Count -gt 0 -and $lostNames.Count -le 10) {
  'lost EvaEvents:'
  $lostNames | ForEach-Object { "  $_" }
  ''
}

if ($topSideSounds -gt 0) {
  'VERDICT: FAILS -> nested group at top level -> INI_UNKNOWN_TOKEN (INI.cpp:426)'
  '         that throw is outside the per-block try/catch, so it reaches GameEngine.cpp:736'
  '         and prints the BARE "Uncaught Exception during initialization."'
}
elseif ($swallowed -gt 0) {
  "VERDICT: SILENTLY CORRUPT -> only $registered of $evaTotal EvaEvents register."
  "         $swallowed header(s) were consumed as unknown fields of the previous event."
  '         This does NOT throw, so it is not by itself a boot crash -- but those EVA'
  '         announcements never fire.'
}
else {
  "VERDICT: STRUCTURALLY OK -> all $registered EvaEvents register, nothing at top level."
}
