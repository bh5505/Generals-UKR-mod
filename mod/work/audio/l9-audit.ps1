# l9-audit.ps1 -- integrity audit of lane L9 artifacts.
param([string]$Root = "C:\Users\libby\Default Project")
$voiceInis = @(
  (Join-Path $Root 'mod\uk\Data\INI\Voice\UkrVoicePilot.ini'),
  (Join-Path $Root 'mod\uk\Data\INI\Voice\UkrVoiceRollout.ini')
)
$keyFields = @('Type','Volume','Control','Sounds')

"### 1. Clone AudioEvent block integrity ###"
$tot = 0; $noSounds = 0; $noType = 0; $noVol = 0; $badClose = 0
$names = @{}
foreach ($f in $voiceInis) {
  if (-not (Test-Path $f)) { "MISSING FILE $f"; continue }
  $cur = $null; $haveType = $false; $haveSounds = $false; $haveVol = $false
  foreach ($raw in (Get-Content $f)) {
    $l = $raw.Trim()
    if ($l -match '^;') { continue }
    if ($l -match '^AudioEvent\s+(\S+)') {
      $cur = $Matches[1]; $tot++
      if ($names.ContainsKey($cur)) { "DUP EVENT DEFINITION: $cur (in " + (Split-Path $f -Leaf) + ")" } else { $names[$cur] = $f }
      $haveType = $false; $haveSounds = $false; $haveVol = $false
      continue
    }
    if ($null -ne $cur) {
      if ($l -match '^Type\s*=')    { $haveType = $true }
      if ($l -match '^Sounds\s*=')  { $haveSounds = $true }
      if ($l -match '^Volume\s*=')  { $haveVol = $true }
      if ($l -eq 'End') {
        if (-not $haveSounds) { "NO SOUNDS: $cur"; $noSounds++ }
        if (-not $haveType)   { "NO TYPE  : $cur"; $noType++ }
        if (-not $haveVol)    { "NO VOLUME: $cur"; $noVol++ }
        $cur = $null
      }
    }
  }
  if ($null -ne $cur) { "UNCLOSED BLOCK at EOF in " + (Split-Path $f -Leaf); $badClose++ }
}
"total events: $tot | no Sounds: $noSounds | no Type: $noType | no Volume: $noVol | unclosed: $badClose"

"### 2. Column-0 End count vs AudioEvent count (premature-close guard) ###"
foreach ($f in $voiceInis) {
  if (-not (Test-Path $f)) { continue }
  $c = Get-Content $f
  $ev = @($c | Where-Object { $_ -match '^\s*AudioEvent\s' }).Count
  $ends = @($c | Where-Object { $_ -match '^End\s*$' }).Count
  # every End in these files should be col-0 because blocks are flat
  $col0 = @($c | Where-Object { $_ -match '^End\s*$' }).Count
  $indented = @($c | Where-Object { $_ -match '^\s+End\s*$' }).Count
  "{0}: events={1} End@col0={2} End@indent={3} -> {4}" -f (Split-Path $f -Leaf), $ev, $col0, $indented, $(if ($ev -eq $col0) { 'PASS' } else { 'FAIL' })
}

"### 3. Eva.ini structure ###"
$eva = Join-Path $Root 'mod\uk\Data\INI\Eva.ini'
$c = Get-Content $eva
$ev = @($c | Where-Object { $_ -match '^\s*EvaEvent\s' }).Count
$col0 = @($c | Where-Object { $_ -match '^End\s*$' }).Count
$indented = @($c | Where-Object { $_ -match '^\s+End\s*$' }).Count
"Eva.ini: EvaEvent={0} End@col0={1} End@indented={2}" -f $ev, $col0, $indented
# SideSounds nesting: every SideSounds must be inside an EvaEvent
$depth = 0; $ssAtTop = 0
foreach ($l in $c) {
  if ($l -match '^\s*EvaEvent\s') { $depth++ }
  elseif ($l -match '^\s*SideSounds\s*$') { if ($depth -eq 0) { $ssAtTop++ } }
  elseif ($l -match '^End\s*$') { if ($depth -gt 0) { $depth-- } }
}
"SideSounds blocks at top level (must be 0): $ssAtTop"
"unclosed EvaEvent at EOF (must be 0): $depth"

"### 4. Every Sounds ref in Eva.ini resolves to a DialogEvent ###"
$speechFiles = @()
$speechFiles += (Join-Path $Root 'mod\uk\Data\INI\Speech\EvaUkrainian.ini')
$defs = @{}
foreach ($sf in $speechFiles) {
  foreach ($l in (Get-Content $sf)) { if ($l -match '^DialogEvent\s+(\S+)') { $defs[$Matches[1]] = 1 } }
}
"Ukraine DialogEvents defined in mod: $($defs.Count)"
$bad = 0; $ukrRefs = 0
foreach ($l in $c) {
  if ($l -match '^\s*Sounds\s*=\s*(.+)$') {
    $val = ($Matches[1] -replace ';.*$','').Trim()
    if ($val -match 'EvaUkr') {
      $ukrRefs++
      if (-not $defs.ContainsKey($val)) { "DANGLING: $val"; $bad++ }
    }
  }
}
"Ukraine Sounds refs in Eva.ini: $ukrRefs | dangling: $bad"

"### 5. DialogEvent file existence ###"
$spDir = Join-Path $Root 'mod\uk\Data\Audio\Speech\English'
$miss = 0
foreach ($l in (Get-Content $speechFiles[0])) {
  if ($l -match '^\s*Filename\s*=\s*(\S+)') {
    $p = Join-Path $spDir $Matches[1]
    if (-not (Test-Path $p)) { "MISSING WAV: $($Matches[1])"; $miss++ }
  }
}
"missing EVA wavs: $miss"
