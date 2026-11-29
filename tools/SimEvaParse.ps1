# SimEvaParse.ps1 - simulate INI::load over Eva.ini, faithfully, to find the FIRST token that
# reaches top level as an unregistered block.
#
# The simulation mirrors three code paths exactly:
#   INI::load            (INI.cpp:389-431)  reads a line, findBlockParse(firstWord)
#     - known block  -> call parse fn, which recurses via initFromINI until `End`
#     - unknown word -> throw INI_UNKNOWN_TOKEN  (INI.cpp:426)  == BARE crash
#   INI::initFromINI     (INI.cpp:1517-1585) consumes lines until `End`, recursing for nested groups
#
# Eva.ini has exactly two block openers (EvaEvent, SideSounds), so this is exact, not a guess.
param(
  [Parameter(Mandatory=$true)][string]$Path
)
$ErrorActionPreference = 'Stop'
$L = [IO.File]::ReadAllLines($Path)

function Clean([string]$s) { ($s -replace ';.*$','').Trim() }

# ---- file-level function ----
$i = 0
$blocksSeen = 0
$swallowed = New-Object System.Collections.Generic.List[string]
while ($i -lt $L.Count) {
  $t = Clean $L[$i]
  if ($t -eq '') { $i++; continue }

  $word = ($t -split '[\s=]+')[0]

  if ($word -ceq 'EvaEvent') {
    $name = ($t -split '\s+')[1]
    $start = $i
    $blocksSeen++
    # initFromINI over the EvaEvent body: consume until the matching `End`, recursing on SideSounds
    $i++            # move past the EvaEvent header line
    $depth = 1
    while ($i -lt $L.Count -and $depth -gt 0) {
      $b = Clean $L[$i]
      if ($b -eq '') { $i++; continue }
      $bw = ($b -split '[\s=]+')[0]
      if ($bw -ceq 'EvaEvent') {
        # A second header inside a block is an UNKNOWN FIELD: DEBUG_CRASH only, then discarded
        # (INI.cpp:1564-1568). It does not throw, and it is NOT a block.
        $swallowed += (($b -split '\s+')[1])
      }
      elseif ($bw -ceq 'SideSounds') { $depth++ }
      elseif ($b -ceq 'End') { $depth-- }
      # any other line is a field or an ignored/unknown field: DEBUG_CRASH only, no throw
      $i++
    }
    if ($depth -ne 0) {
      "  EvaEvent '$name' (line $($start+1)) consumed to EOF without closing."
      "  -> initFromINI hits EOF -> INI_MISSING_END_TOKEN (INI.cpp:1575-1581)"
      "  -> inside the per-block try/catch -> INIException -> reported WITH file+line"
      ''
      "FIRST STRUCTURAL FAILURE: EvaEvent '$name' at line $($start+1) is short of its final End."
      return
    }
  }
  else {
    # top level, and the word is NOT a registered block -> this is the BARE crash path
    "  TOP-LEVEL unregistered word '$word' at line $($i+1):  $t"
    "  -> INI::findBlockParse fails -> throw INI_UNKNOWN_TOKEN (INI.cpp:426)"
    "  -> OUTSIDE the per-block try/catch -> GameEngine.cpp:736"
    "  -> BARE 'Uncaught Exception during initialization.'"
    ''
    "FIRST STRUCTURAL FAILURE: top-level unknown block '$word' at line $($i+1)."
    return
  }
}
''
"Parsed $blocksSeen top-level blocks; reached end of file with no structural error."
if ($swallowed.Count -gt 0) {
  ""
  "SWALLOWED: $($swallowed.Count) EvaEvent header(s) were consumed as unknown fields of the"
  "previous event and never registered (DEBUG_CRASH only, no throw):"
  $swallowed | Select-Object -First 10 | ForEach-Object { "    $_" }
  ""
  "VERDICT: NO THROW, BUT SILENTLY CORRUPT -- only $blocksSeen of $($blocksSeen + $swallowed.Count) EvaEvents take effect."
} else {
  "VERDICT: STRUCTURALLY CLEAN"
}
