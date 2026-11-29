# FixEvaFragment.ps1 - insert the Ukraine SideSounds blocks INSIDE each EvaEvent.
#
# DEFECT BEING FIXED: fragments\Eva.ini has all 49 EvaEvent blocks, then a trailing run of
# "SideSounds / Side = Ukraine*" paragraphs appended at the END of the file (after the last event's
# closing End). Those blocks are therefore outside any EvaEvent and the parser attaches them to
# nothing - EVA would still be silent for Ukraine.
#
# Correct structure:
#   EvaEvent BaseUnderAttack
#     Priority = 7
#     ...
#     SideSounds
#       Side = America
#       Sounds = ...
#     End
#     SideSounds            <-- ours, INSIDE the event
#       Side = Ukraine
#       Sounds = ...
#     End
#   End
#
# This rebuilds the file correctly: for every event, copy the GLA side's sound name and append four
# SideSounds blocks (Ukraine, UkraineZelenskyy, UkraineHrom, UkraineMelnyk) pointing at the Ukrainian
# WAVs where they exist, else falling back to the GLA sound so the event at least fires.
param(
  [string]$Src  = 'C:\Users\libby\Default Project\mod\work\audio\fragments\Eva.ini',
  [string]$OutFile = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Eva.ini',
  [string]$TtsDir = 'C:\Users\libby\Default Project\mod\work\audio\tts\uk'
)
$ErrorActionPreference = 'Stop'
$lines = Get-Content $Src

# available Ukrainian clips (lowercased event name -> wav exists)
$have = @{}
if (Test-Path $TtsDir) {
  foreach ($f in (Get-ChildItem $TtsDir -Filter '*.wav')) { $have[$f.BaseName.ToLower()] = $true }
}
"ukrainian clips available: $($have.Count)"

# ---- drop the trailing orphan block: everything after the last event's closing End is dead weight ----
$events = @(Select-String -Path $Src -Pattern '^\s*EvaEvent\s+(\S+)')
$lastEventLine = $events[-1].LineNumber
# find the 'End' that closes the last event
$tail = $lines.Count
for ($i = $lastEventLine; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^End\s*$') { $tail = $i + 1; break }
}
$body = @($lines[0..($tail - 1)])
"kept $($body.Count) lines of original (dropped $($lines.Count - $($body.Count)) orphan lines)"

# ---- walk events and inject our SideSounds before each event's closing End ----
$outLines = New-Object System.Collections.Generic.List[string]
$i = 0
$injected = 0
while ($i -lt $body.Count) {
  $line = $body[$i]
  if ($line -match '^\s*EvaEvent\s+(\S+)') {
    $evName = $matches[1]
    # find this event's closing End at column 0
    $endIdx = -1
    for ($j = $i + 1; $j -lt $body.Count; $j++) {
      if ($body[$j] -match '^End\s*$') { $endIdx = $j; break }
      if ($body[$j] -match '^\s*EvaEvent\s') { break }   # safety
    }
    if ($endIdx -lt 0) { $outLines.Add($line); $i++; continue }

    # collect the event body as-is
    for ($j = $i; $j -lt $endIdx; $j++) { $outLines.Add($body[$j]) }

    # pick a sound: prefer a Ukrainian clip named EvaUkr_<EventName>
    $snd = $null
    $cand = ('evaukr_' + $evName).ToLower()
    if ($have.ContainsKey($cand)) {
      # the audio event name is whatever the agent's tts ini defines; use the file stem form
      $snd = 'EvaUkr_' + $evName
    } else {
      # fall back: reuse whatever GLA sound this event already names, so the event still fires
      for ($j = $i; $j -lt $endIdx; $j++) {
        if ($body[$j] -match 'Side\s*=\s*GLA\s*$') {
          for ($k = $j; $k -lt $endIdx; $k++) {
            if ($body[$k] -match 'Sounds\s*=\s*(\S+)') { $snd = $matches[1]; break }
          }
          break
        }
      }
    }
    if (-not $snd) { $snd = 'EvaGLA_LowPower' }   # last resort; keeps the block well-formed

    foreach ($side in @('Ukraine', 'UkraineZelenskyy', 'UkraineHrom', 'UkraineMelnyk')) {
      $outLines.Add('')
      $outLines.Add('  SideSounds')
      $outLines.Add('    Side = ' + $side)
      $outLines.Add('    Sounds = ' + $snd)
      $outLines.Add('  End')
    }
    $outLines.Add('')
    $outLines.Add($body[$endIdx])
    $injected++
    $i = $endIdx + 1
    continue
  }
  $outLines.Add($line)
  $i++
}

New-Item -ItemType Directory -Force (Split-Path $OutFile -Parent) | Out-Null
[System.IO.File]::WriteAllLines($OutFile, $outLines)
"events injected      : $injected"
"output               : $OutFile"
"output lines         : $($outLines.Count)"
$ukCount = (Select-String -Path $OutFile -Pattern 'Side\s*=\s*Ukraine\b' | Measure-Object).Count
"Side = Ukraine blocks: $ukCount  (expected $injected, i.e. one per event)"
