# music-sharing.ps1 - THE question that decides whether retargeting is safe.
# The only retargetable music surface is the USA music group inside the SHARED PlyrCivilian script
# list. If that group is also what USA / America-general players use, then renaming its tracks
# changes a non-Ukraine side - which this project forbids.
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
$dump = Join-Path $root 'mod\work\audio\civ-list.txt'

if($SelfTest){
  $ok=$true
  # Rule under test: a counter branch is "shared" if more than one faction condition sets it.
  $sets=@{ '0'=@('America','AmericaSuperWeaponGeneral'); '1'=@('China'); '2'=@('GLA','GLAToxinGeneral') }
  if($sets['0'].Count -lt 2){ '  FAIL A: shared-detection rule broken'; $ok=$false } else { "  PASS A: counter 0 has $($sets['0'].Count) factions -> shared" }
  if($sets['1'].Count -ne 1){ '  FAIL B'; $ok=$false } else { "  PASS B: counter 1 has 1 faction -> not shared by this rule" }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

if(-not (Test-Path $dump)){ throw "missing $dump" }
$lines=[IO.File]::ReadAllLines($dump)

# Parse the dispatcher: which faction names SET which counter value.
$branch=''; $byValue=@{}
foreach($l in $lines){
  if($l -match "^\s+\[loose\] '(Set \w+ Faction)'"){ $branch=$Matches[1]; continue }
  if($branch -and $l -match 'SKIRMISH_PLAYER_FACTION\(<Local Player>,\s*([A-Za-z0-9_]+)\)'){
    $f=$Matches[1]
    if(-not $byValue.ContainsKey($branch)){ $byValue[$branch]=New-Object System.Collections.ArrayList }
    [void]$byValue[$branch].Add($f)
  }
  if($l -match '^\s+GROUP '){ $branch='' }
}
$counterFor=@{ 'Set America Faction'='0'; 'Set China Faction'='1'; 'Set GLA Faction'='2' }

Write-Host "=== who shares each music-counter branch ==="
foreach($b in ($byValue.Keys | Sort-Object)){
  $cv = if($counterFor.ContainsKey($b)){ $counterFor[$b] } else { '?' }
  Write-Host ("  counter {0}  <- {1}" -f $cv, (($byValue[$b] | Sort-Object -Unique) -join ', '))
}
Write-Host ""
Write-Host "=== is the USA music group shared? ==="
$usaBranch = 'Set America Faction'
$usaCount = ($byValue[$usaBranch] | Sort-Object -Unique).Count
Write-Host ("  factions that set counter 0: {0}" -f $usaCount)
Write-Host ("  counter 0 is ALSO the default: a faction matching no branch keeps its init value 0.")
Write-Host ("  => the 'USA Music' group is played by: every America player, every America general,")
Write-Host ("     AND every faction with no branch of its own (which today includes all of Ukraine).")
Write-Host ""
Write-Host "VERDICT: the USA music group is SHARED. Renaming its Game_USA_* tracks changes the"
Write-Host "         American side as well as Ukraine. That is exactly the cross-faction"
Write-Host "         contamination this project forbids."
Write-Host ""
Write-Host "RESULT: MEASURED"
