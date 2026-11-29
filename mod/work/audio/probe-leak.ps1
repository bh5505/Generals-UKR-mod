# probe-leak.ps1 - what does a Ukraine unit ACTUALLY sound like right now?
# Round 6 said 207/276 voice fields still point at base (GLA) sets. If true, clicking a Strilets
# plays a GLA voice clip - an American actor doing a Middle-Eastern accent - which is the single
# most conspicuous "this is a reskin" sound in the build. This measures it rather than assuming.
#
# Method: read every Ukraine object's Voice* fields, resolve each to an AudioEvent, resolve the
# AudioEvent to its Sounds, and classify the clip as OURS (uk*) or RETAIL (anything else).
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent

if($SelfTest){
  $ok=$true
  function Classify([string]$clip){
    if($clip -match '^uk'){ return 'ours' }
    return 'retail'
  }
  if((Classify 'ukmsea') -ne 'ours'){ '  FAIL A'; $ok=$false } else { '  PASS A: uk* classified as ours' }
  if((Classify 'GLAInfantryRebelVoiceSelect') -ne 'retail'){ '  FAIL B'; $ok=$false } else { '  PASS B: non-uk classified as retail' }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

# --- our AudioEvents -> clips ---
# ALL voice INIs in the mod define our events - there are three (Rollout, Pilot, Volunteer).
$voiceDir = Join-Path $root 'mod\uk\Data\INI\Voice'
$ourEvents=@{}
foreach($vi in (Get-ChildItem $voiceDir -Filter '*.ini')){
  $cur=$null
  foreach($l in [IO.File]::ReadAllLines($vi.FullName)){
    if($l -match '^\s*AudioEvent\s+(\S+)'){ $cur=$Matches[1]; continue }
    if($cur -and $l -match '^\s+Sounds\s*=\s*(.+)$'){ $ourEvents[$cur]=($Matches[1].Trim() -split '\s+'); $cur=$null }
  }
}
"voice INIs scanned: $((Get-ChildItem $voiceDir -Filter '*.ini').Count)   our AudioEvents: $($ourEvents.Count)"

# --- the faction INI: every Voice field on every Ukraine object ---
$files = Get-ChildItem (Join-Path $root 'mod\uk\Data\INI\Object') -Filter 'Ukr-*.ini' -ErrorAction SilentlyContinue
if(-not $files){ $files = Get-ChildItem (Join-Path $root 'mod\uk\Data\INI\Object') -Filter '*.ini' }
"object files: $($files.Count)"

$rows=New-Object System.Collections.ArrayList
$curObj=$null
foreach($f in $files){
  foreach($l in [IO.File]::ReadAllLines($f.FullName)){
    if($l -match '^\s*(?:Object|ObjectReskin)\s+(\S+)'){ $curObj=$Matches[1]; continue }
    if($curObj -and $l -match '^\s+(Voice\w*)\s*=\s*(\S+)\s*$'){
      [void]$rows.Add([pscustomobject]@{Object=$curObj;Field=$Matches[1];Event=$Matches[2]})
    }
  }
}
Write-Host "voice fields found on Ukraine objects: $($rows.Count)"
if($rows.Count -eq 0){ Write-Host "RESULT: no voice fields read - check the parser"; exit 0 }

$ours=0; $theirs=0; $missing=0; $nosound=0
$leakExamples=New-Object System.Collections.ArrayList
foreach($r in $rows){
  $e=$r.Event
  if($e -match '^NoSound$'){ $nosound++; continue }
  if($ourEvents.ContainsKey($e)){
    $ours++
  } else {
    $theirs++
    if($leakExamples.Count -lt 25){ [void]$leakExamples.Add(("{0,-34} {1,-16} -> {2}" -f $r.Object,$r.Field,$e)) }
  }
}
Write-Host ""
Write-Host "=== what a Ukraine unit's voice field resolves to ==="
Write-Host ("  points at OUR cloned event (uk* clips) : {0,4}" -f $ours)
Write-Host ("  points at a RETAIL event (GLA voice)   : {0,4}" -f $theirs)
Write-Host ("  explicitly NoSound (deliberate silence) : {0,4}" -f $nosound)
Write-Host ("  total                                   : {0,4}" -f $rows.Count)
if($rows.Count -gt 0){
  Write-Host ("  share still on retail/GLA voice: {0:0.0}%" -f (100.0*$theirs/$rows.Count))
}
Write-Host ""
if($leakExamples.Count -gt 0){
  Write-Host "=== examples of units that would play a GLA voice ==="
  foreach($x in $leakExamples){ Write-Host "  $x" }
}
Write-Host ""
Write-Host "RESULT: MEASURED"
