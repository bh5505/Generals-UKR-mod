# A16_Gaps.ps1 - find EMPTY slots inside our command sets.
#
# WHY: an unfilled slot in a CommandSet is not an error. The grid still reserves the position, the
# button hit-test grid still covers it, and the engine draws the empty well (near-black). So a
# CommandSet with 4 of its slots filled out of 14 shows ~10 black, "clickable" tiles - which is
# exactly the reported symptom, and no MappedImage gate will ever see it.
param(
  [string]$SetDir='C:\Users\libby\Default Project\mod\uk\Data\INI\CommandSet',
  [int]$MaxSlot=14
)
$ErrorActionPreference='Stop'
$rows=New-Object System.Collections.Generic.List[object]
foreach($f in (Get-ChildItem $SetDir -Filter '*.ini')){
  $lines=[System.IO.File]::ReadAllLines($f.FullName)
  $cur=$null; $slots=@{}
  for($i=0;$i -lt $lines.Count;$i++){
    $s=$lines[$i] -replace '\s*;.*$',''
    if($s -match '^\s*CommandSet\s+(\S+)'){ $cur=$matches[1]; $slots=@{}; continue }
    if(-not $cur){continue}
    if($s -match '^\s*(\d+)\s*=\s*(\S+)'){ $slots[[int]$matches[1]]=$matches[2] }
    if($s -match '^\s*End\s*$'){
      $empty=@(); for($k=1;$k -le $MaxSlot;$k++){ if(-not $slots.ContainsKey($k)){ $empty+=$k } }
      $rows.Add([pscustomobject]@{Set=$cur;Filled=$slots.Count;Empty=$empty.Count;EmptySlots=($empty -join ',')})
      $cur=$null
    }
  }
}
'{0,-44} {1,7} {2,7}  {3}' -f 'COMMAND SET','FILLED','EMPTY','EMPTY SLOTS'
'-'*100
foreach($r in ($rows | Sort-Object -Property @{Expression='Empty';Descending=$true},Set)){
  $flag=if($r.Empty -ge 5){'  <<< mostly empty'}else{''}
  '{0,-44} {1,7} {2,7}  {3}{4}' -f $r.Set,$r.Filled,$r.Empty,$r.EmptySlots,$flag
}
''
"sets: $($rows.Count)"
"sets with >=5 empty slots: $(@($rows | Where-Object {$_.Empty -ge 5}).Count)"
"total empty slots: $(($rows | Measure-Object Empty -Sum).Sum)"
''
'--- science panels only (the PURCHASE_SCIENCE grid the user is looking at) ---'
$sci=$rows | Where-Object { $_.Set -match 'SCIENCE' }
foreach($r in $sci){ '{0,-44} filled={1,-3} empty={2,-3} [{3}]' -f $r.Set,$r.Filled,$r.Empty,$r.EmptySlots }
