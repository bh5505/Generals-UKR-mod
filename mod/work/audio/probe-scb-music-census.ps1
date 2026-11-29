# probe-scb-music-census.ps1 - READ ONLY. Answer three questions with counts and byte offsets:
#  Q1  Every MUSIC_SET_TRACK action: which track name string does it carry?
#  Q2  Every 'Music - Faction' SET_COUNTER value and every COUNTER(...,2,N) test value.
#  Q3  Is there ANY branch that sets the music counter for a Ukraine faction?
# Reuses the source-verified parser in mod\work\aitest\DumpScb.ps1 (enum tables there).
param([string]$Scb='',[string]$OutFile='')
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
if(-not $Scb){ $Scb = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
if(-not $OutFile){ $OutFile = Join-Path $root 'mod\work\audio\scb-music-census.txt' }
& (Join-Path $root 'mod\work\aitest\DumpScb.ps1') -Scb $Scb -OutFile $OutFile | Out-Null
$lines = [IO.File]::ReadAllLines($OutFile)

"=== Q1  MUSIC_SET_TRACK actions, by track name ==="
$tracks=@{}
$order=New-Object System.Collections.ArrayList
foreach($l in $lines){
  if($l -match 'DO MUSIC_SET_TRACK\(([^,]+),([^,]+),([^\)]+)\)'){
    $t=$Matches[1].Trim()
    if(-not $tracks.ContainsKey($t)){ $tracks[$t]=0; [void]$order.Add($t) }
    $tracks[$t]++
  }
}
foreach($t in $order){ "  {0,-20} {1,3}" -f $t,$tracks[$t] }
"  TOTAL MUSIC_SET_TRACK = " + (($tracks.Values | Measure-Object -Sum).Sum)
"  distinct track names  = $($tracks.Count)"

""
"=== Q2  Music - Faction counter values ==="
$sets=@{}
foreach($l in $lines){
  if($l -match 'SET_COUNTER\(Music - Faction,\s*(-?\d+)\)'){
    $v=$Matches[1]; if(-not $sets.ContainsKey($v)){$sets[$v]=0}; $sets[$v]++
  }
}
"  SET_COUNTER(Music - Faction, V):"
if($sets.Count -eq 0){ "    (none)" }
foreach($k in ($sets.Keys|Sort-Object)){ "    V=$k  count=$($sets[$k])" }
$tests=@{}
foreach($l in $lines){
  if($l -match 'COUNTER\(Music - Faction,\s*2,\s*(-?\d+)\)'){
    $v=$Matches[1]; if(-not $tests.ContainsKey($v)){$tests[$v]=0}; $tests[$v]++
  }
}
"  COUNTER(Music - Faction,2,V) tests:"
foreach($k in ($tests.Keys|Sort-Object)){ "    V=$k  count=$($tests[$k])" }

""
"=== Q3  Every '-Faction' test: which faction enums does the dispatcher recognise? ==="
foreach($l in $lines){
  if($l -match 'SKIRMISH_PLAYER_FACTION\(<Local Player>,\s*([A-Za-z0-9_]+)\)'){
    "    {0}" -f $Matches[1]
  }
}

""
"=== Q4  Ukraine-side script lists: how many scripts, and are any music? ==="
foreach($l in $lines){
  if($l -match "side='(SkirmishUkraine[^']*)'"){ "    LIST {0}" -f $Matches[1] }
}
$inUkr=$false
foreach($l in $lines){
  if($l -match "side='(SkirmishUkraine[^']*)'"){ $inUkr=$true; "... $($Matches[1]):" ; continue }
  if($inUkr -and $l -match "side='"){ $inUkr=$false }
  if($inUkr -and $l.Trim()){ "      " + $l.Trim() }
}
"RESULT: MEASURED"
