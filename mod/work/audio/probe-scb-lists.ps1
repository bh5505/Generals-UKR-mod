# probe-scb-lists.ps1 - READ ONLY. Exact byte offsets of every top-level ScriptList, plus a hexdump of
# each list's payload so the record layout can be read rather than guessed.
param([switch]$Hex, [string]$Scb = '')
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
if(-not $Scb){ $Scb = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
$b=[IO.File]::ReadAllBytes($Scb)
function L32([int]$i){ [BitConverter]::ToInt32($b,$i) }
function U16([int]$i){ [BitConverter]::ToUInt16($b,$i) }
function U32([int]$i){ [BitConverter]::ToUInt32($b,$i) }
$toc=L32 4; $p=8; $nm=@{}
for($k=0;$k -lt $toc;$k++){ $l=$b[$p];$p++; $nm[[uint32](U32 ($p+$l))]=[Text.Encoding]::ASCII.GetString($b,$p,$l); $p+=$l+4 }
# top spans
$q=$p; $psl=$null; $sp=$null
while($q -le $b.Length-10){
  $id=U32 $q; $sz=L32 ($q+6); $n=$nm[[uint32]$id]
  $o=[pscustomobject]@{Name=$n;Id=$id;Data=$q+10;Size=$sz;End=$q+10+$sz}
  if($n -eq 'PlayerScriptsList'){$psl=$o}
  if($n -eq 'ScriptsPlayers'){$sp=$o}
  $q=$q+10+$sz
}
$sides=@(); $q=$sp.Data+4; $c=L32 $q; $q+=4
for($i=0;$i -lt $c;$i++){ $l=U16 $q;$q+=2; $sides+=[Text.Encoding]::ASCII.GetString($b,$q,$l); $q+=$l }

$q=$psl.Data; $idx=0
"idx side                          hdrOff      dataOff     size"
while($q -lt $psl.End){
  $id=U32 $q; $sz=L32 ($q+6)
  $n=$nm[[uint32]$id]
  if($n -ne 'ScriptList'){ "  !! expected ScriptList got $n at $q"; break }
  "{0,3} {1,-28} {2,9}  {3,9} {4,9}" -f $idx,$sides[$idx],$q,($q+10),$sz
  if($Hex -and $sz -lt 400){
    $d=$q+10; $e=$d+$sz
    for($i=$d;$i -lt $e;$i+=16){
      $s1=New-Object Text.StringBuilder; $s2=New-Object Text.StringBuilder
      for($j=0;$j -lt 16 -and $i+$j -lt $e;$j++){
        [void]$s1.Append(('{0:x2} ' -f $b[$i+$j]))
        $ch=$b[$i+$j]; if($ch -ge 32 -and $ch -lt 127){[void]$s2.Append([char]$ch)}else{[void]$s2.Append('.')}
      }
      "      {0,9}  {1,-48} |{2}|" -f $i,$s1.ToString(),$s2.ToString()
    }
  }
  $q=$q+10+$sz; $idx++
}
