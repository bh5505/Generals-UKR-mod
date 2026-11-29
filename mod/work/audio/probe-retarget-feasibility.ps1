# probe-retarget-feasibility.ps1 - READ ONLY. Decides whether "in-match music by same-length byte
# substitution" is possible, by arithmetic over the REAL strings in the file (not by opinion).
#
# The dispatcher lives in ScriptList 13 'PlyrCivilian' (shared by the local player of any faction):
#   'Set America Faction' : 4x SKIRMISH_PLAYER_FACTION(<Local Player>, <FactionName>) -> SET_COUNTER(Music - Faction, 0)
#   'Set China Faction'   : 4x ... -> SET_COUNTER(Music - Faction, 1)
#   'Set GLA Faction'     : 4x ... -> SET_COUNTER(Music - Faction, 2)
# A faction that matches NO branch leaves the counter at its default, 0, which is the USA branch.
#
# A same-length substitution needs a Ukraine Side name whose length EXACTLY equals the retail name
# being replaced. This script enumerates the real lengths on both sides and reports every match.
param([switch]$SelfTest)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent

# --- the real retail faction test strings, read from the built dump ---
$dump = Join-Path $root 'mod\work\audio\civ-list.txt'
if(-not (Test-Path $dump)){ throw "missing $dump (run DumpScb.ps1 -DumpList 13 first)" }
$retail = New-Object System.Collections.ArrayList
$branch = ''
$lines = [IO.File]::ReadAllLines($dump)
for($i=0;$i -lt $lines.Count;$i++){
  if($lines[$i] -match "^\s+\[loose\] '(Set \w+ Faction)'"){ $branch=$Matches[1]; continue }
  if($branch -and $lines[$i] -match 'SKIRMISH_PLAYER_FACTION\(<Local Player>,\s*([A-Za-z0-9_]+)\)'){
    [void]$retail.Add([pscustomobject]@{Branch=$branch;Name=$Matches[1];Len=$Matches[1].Length})
  }
  if($lines[$i] -match '^\s+GROUP '){ $branch='' }
}

# --- the real Ukraine Side names (this file is the authority, not memory) ---
$tmpl = Join-Path $root 'mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini'
if(-not (Test-Path $tmpl)){ throw "missing $tmpl" }
$ukr = New-Object System.Collections.ArrayList
foreach($l in [IO.File]::ReadAllLines($tmpl)){
  if($l -match '^\s*Side\s*=\s*(\S+)'){
    $s=$Matches[1]
    if(-not ($ukr | Where-Object {$_.Name -eq $s})){ [void]$ukr.Add([pscustomobject]@{Name=$s;Len=$s.Length}) }
  }
}

if($SelfTest){
  # The length-equality rule must REJECT a 1-off pair and ACCEPT an exact pair. If it cannot do both
  # it is not a check.
  $ok=$true
  $a='GLAToxinGeneral'.Length; $b='UkraineZelenskyy'.Length
  if($a -eq $b){ '  FAIL A: unequal-length control collided'; $ok=$false } else { "  PASS A: 15 vs 16 rejected (GLAToxinGeneral vs UkraineZelenskyy)" }
  $c='America'.Length; $d='Ukraine'.Length
  if($c -ne $d){ '  FAIL B: equal-length control did not match'; $ok=$false } else { "  PASS B: 7 vs 7 accepted (America vs Ukraine)" }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

"=== retail faction tests in the music dispatcher (PlyrCivilian), measured from the file ==="
foreach($r in $retail){ "  {0,-22} len={1,2}  {2}" -f $r.Name,$r.Len,$r.Branch }
"  total tests: $($retail.Count)"
""
"=== Ukraine Side names (source: UkrainePlayerTemplate.ini) ==="
foreach($u in $ukr){ "  {0,-24} len={1,2}" -f $u.Name,$u.Len }
""
"=== candidate same-length substitutions ==="
$found=0
foreach($r in $retail){
  foreach($u in $ukr){
    if($r.Len -eq $u.Len){
      $found++
      "  MATCH  '{0}' -> '{1}'  ({2} == {3})  branch='{4}'" -f $r.Name,$u.Name,$r.Len,$u.Len,$r.Branch
    }
  }
}
if($found -eq 0){ "  NONE." }
""
"=== why even the single match is a no-op ==="
foreach($r in $retail){ if($r.Name -eq 'America'){ "  'America' is in branch '$($r.Branch)', which sets Music - Faction = 0." } }
"  Counter 0 is ALSO the default for any faction that matches no branch."
"  So substituting Ukraine into the America test lands Ukraine on the branch it already gets for free."
""
"RESULT: MEASURED"
