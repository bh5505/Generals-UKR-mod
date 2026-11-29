# A16_SetDiff.ps1 - compare each of our CommandSets against its retail donor, slot by slot.
#
# WHY: ModGen clones base CommandSets and rewrites names. If a rewrite drops a line, the slot becomes
# empty. An empty slot draws nothing but the surrounding chrome is still there, so it reads as a black
# tile in the bar. This finds slots we emptied that the donor filled - a regression we caused.
param(
  [string]$OurSets ='C:\Users\libby\Default Project\mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini',
  [string]$RetailSets='C:\Users\libby\Default Project\mod\work\INIZH\Data\INI\CommandSet.ini'
)
$ErrorActionPreference='Stop'
function Parse([string]$p){
  $h=@{}
  $lines=[System.IO.File]::ReadAllLines($p); $cur=$null; $s=@{}
  for($i=0;$i -lt $lines.Count;$i++){
    $t=$lines[$i] -replace '\s*;.*$',''
    if($t -match '^\s*CommandSet\s+(\S+)'){ $cur=$matches[1]; $s=@{}; continue }
    if(-not $cur){continue}
    if($t -match '^\s*(\d+)\s*=\s*(\S+)'){ $s[[int]$matches[1]]=$matches[2] }
    if($t -match '^\s*End\s*$'){ $h[$cur]=$s; $cur=$null }
  }
  return $h
}
$ours=Parse $OurSets; $retail=Parse $RetailSets

"our command sets   : $($ours.Count)"
"retail command sets: $($retail.Count)"
''
# our sets are prefixed Ukr_ plus the donor name
$rows=New-Object System.Collections.Generic.List[object]
foreach($k in ($ours.Keys | Sort-Object)){
  $donor = $k -replace '^(Ukr_|Zel_|Hrom_|Melnik_)|_*(GLA|SCIENCE)' , ''
  # try explicit candidates
  $cands=@()
  $cands += ($k -replace '^Ukr_','')
  $cands += ($k -replace '^Ukr_Zel_','')
  $cands += ($k -replace '^Ukr_Hrom_','')
  $cands += ($k -replace '^Ukr_Melnik_','')
  $cands += ($k -replace '^Zel_','')
  $cands += ($k -replace '^Hrom_','')
  $cands += ($k -replace '^Melnik_','')
  $cands += ($k -replace '^Ukr_','GLA_')
  $hit=$null
  foreach($c in $cands){ if($retail.ContainsKey($c)){ $hit=$c; break } }
  if(-not $hit){ continue }
  $o=$ours[$k]; $r=$retail[$hit]
  $dropped=@()
  foreach($slot in ($r.Keys | Sort-Object)){
    if($r[$slot] -and -not $o.ContainsKey($slot)){ $dropped += $slot }
  }
  if($dropped.Count){
    $rows.Add([pscustomobject]@{Ours=$k;Donor=$hit;Slots=($dropped -join ',');Count=$dropped.Count})
  }
}

"sets where we EMPTIED a slot the donor filled: $($rows.Count)"
''
if($rows.Count){
  '{0,-44} {1,-30} {2,-5} {3}' -f 'OUR SET','DONOR','N','EMPTIED SLOTS'
  '-'*110
  foreach($x in ($rows | Sort-Object Count -Descending)){
    '{0,-44} {1,-30} {2,-5} {3}' -f $x.Ours,$x.Donor,$x.Count,$x.Slots
  }
} else { 'RESULT: no slot the donor filled was left empty by us' }
