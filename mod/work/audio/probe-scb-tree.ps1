# probe-scb-tree.ps1 - READ ONLY. Recursive structural parse of PlayerScriptsList and a full dump
# of the ScriptGroups/Scripts/Actions inside a chosen script list (default: the one that owns music).
#
# Chunk nesting used by the engine's ScriptList/ScriptGroup/Script/Condition writer:
#   a chunk = [u32 id][u16 ver][i32 size] then payload
#   payload = dict (u16 count, pairs) followed by zero or more child chunks
# This walker is generic and self-checking: a child chunk that does not advance, or that runs past
# its parent, throws. That is deliberate - a silent mis-parse is how wrong conclusions get shipped.
param(
  [string]$Scb = '',
  [int]$ListIndex = -1,
  [int]$MaxDepth = 7,
  [switch]$SelfTest
)
$ErrorActionPreference='Stop'
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
if(-not $Scb){ $Scb = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }

$script:B = $null
$script:Names = @{}
function L32([int]$i){ [BitConverter]::ToInt32($script:B,$i) }
function U16([int]$i){ [BitConverter]::ToUInt16($script:B,$i) }
function U32([int]$i){ [BitConverter]::ToUInt32($script:B,$i) }

function Read-Dict([int]$s,[int]$limit){
  $n = U16 $s; $s += 2
  $pairs = New-Object System.Collections.ArrayList
  for($j=0;$j -lt $n;$j++){
    if($s+4 -gt $limit){ throw "dict header past limit at $s" }
    $kt = U32 $s; $s += 4
    $kid = [uint32]($kt -shr 8); $ty = $kt -band 0xFF
    $kn = $script:Names[$kid]; if(-not $kn){ $kn = "?k$kid" }
    switch($ty){
      0 { $v = [int]$script:B[$s]; $s += 1 }
      1 { $v = L32 $s; $s += 4 }
      2 { $v = [BitConverter]::ToSingle($script:B,$s); $s += 4 }
      3 { $l = U16 $s; $s += 2; $v = [Text.Encoding]::ASCII.GetString($script:B,$s,$l); $s += $l }
      4 { $l = U16 $s; $s += 2; $v = [Text.Encoding]::Unicode.GetString($script:B,$s,($l*2)); $s += $l*2 }
      default { throw "bad dict type $ty for key '$kn' at $s" }
    }
    [void]$pairs.Add([pscustomobject]@{Key=$kn;Kid=$kid;Type=$ty;Value=$v})
  }
  return @{Pairs=$pairs;Next=$s}
}

if($SelfTest){
  $ok=$true
  # Build a synthetic nested chunk: ScriptGroup{ dict, Script{ dict } } and prove the walker
  # descends exactly two levels and consumes exactly the buffer.
  $script:Names = @{ [uint32]3='ScriptGroup'; [uint32]4='Script'; [uint32]100='name' }
  $ms = New-Object System.IO.MemoryStream
  $w  = New-Object System.IO.BinaryWriter($ms)
  $inner = New-Object System.IO.MemoryStream
  $wi = New-Object System.IO.BinaryWriter($inner)
  $wi.Write([uint16]1); $wi.Write([uint32]((100 -shl 8) -bor 3))
  $sb=[Text.Encoding]::ASCII.GetBytes('Inner'); $wi.Write([uint16]$sb.Length); $wi.Write($sb)
  $wi.Flush(); $ib = $inner.ToArray()
  $w.Write([uint32]4); $w.Write([uint16]1); $w.Write([int32]$ib.Length); $w.Write($ib)
  $w.Flush(); $childBytes = $ms.ToArray()
  $outerPayload = New-Object System.IO.MemoryStream
  $wo = New-Object System.IO.BinaryWriter($outerPayload)
  $wo.Write([uint16]1); $wo.Write([uint32]((100 -shl 8) -bor 3))
  $sb2=[Text.Encoding]::ASCII.GetBytes('Outer'); $wo.Write([uint16]$sb2.Length); $wo.Write($sb2)
  $wo.Write($childBytes); $wo.Flush()
  $op = $outerPayload.ToArray()
  # outer chunk header
  $full = New-Object System.IO.MemoryStream
  $wf = New-Object System.IO.BinaryWriter($full)
  $wf.Write([uint32]3); $wf.Write([uint16]1); $wf.Write([int32]$op.Length); $wf.Write($op); $wf.Flush()
  $script:B = $full.ToArray()

  $d = Read-Dict 10 $script:B.Length
  if($d.Pairs.Count -ne 1 -or $d.Pairs[0].Value -ne 'Outer'){ '  FAIL A: outer dict wrong'; $ok=$false } else { "  PASS A: outer dict name=$($d.Pairs[0].Value)" }
  $cid = U32 $d.Next; $csz = L32 ($d.Next+6)
  if($cid -ne 4){ '  FAIL B: child id wrong'; $ok=$false } else { "  PASS B: child chunk id=$cid size=$csz" }
  $cd = Read-Dict ($d.Next+10) ($d.Next+10+$csz)
  if($cd.Pairs[0].Value -ne 'Inner'){ '  FAIL C: inner dict wrong'; $ok=$false } else { "  PASS C: inner dict name=$($cd.Pairs[0].Value)" }
  if($cd.Next -ne ($d.Next+10+$csz)){ '  FAIL D: inner consumed wrong length'; $ok=$false } else { '  PASS D: inner consumed exactly its chunk' }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$script:B = [IO.File]::ReadAllBytes($Scb)
$tocCount = L32 4; $p=8
for($k=0;$k -lt $tocCount;$k++){
  $len=$script:B[$p];$p++
  $nm=[Text.Encoding]::ASCII.GetString($script:B,$p,$len);$p+=$len
  $id=U32 $p;$p+=4
  $script:Names[[uint32]$id]=$nm
}
$tocEnd=$p

function Read-Spans([int]$start){
  $out=New-Object System.Collections.ArrayList
  $q=$start
  while($q -le $script:B.Length-10){
    $id=U32 $q; $sz=L32 ($q+6)
    $nm=$script:Names[[uint32]$id]; if(-not $nm){$nm="?$id"}
    [void]$out.Add([pscustomobject]@{Name=$nm;Id=[uint32]$id;Hdr=$q;Data=$q+10;Size=$sz;End=$q+10+$sz})
    $q=$q+10+$sz
  }
  return ,$out
}
$top = Read-Spans $tocEnd
$psl = $top | Where-Object Name -eq 'PlayerScriptsList' | Select-Object -First 1
$sp  = $top | Where-Object Name -eq 'ScriptsPlayers'   | Select-Object -First 1

# side names
$sideNames=@()
$q=$sp.Data; $q+=4; $cnt=L32 $q; $q+=4
for($i=0;$i -lt $cnt;$i++){ $l=U16 $q;$q+=2; $sideNames+=[Text.Encoding]::ASCII.GetString($script:B,$q,$l); $q+=$l }

# top-level ScriptList spans inside PlayerScriptsList
$lists=New-Object System.Collections.ArrayList
$q=$psl.Data; $pslEnd=$psl.Data+$psl.Size; $idx=0
while($q -lt $pslEnd){
  $id=U32 $q; $ver=U16 ($q+4); $sz=L32 ($q+6)
  $nm=$script:Names[[uint32]$id]
  if($nm -ne 'ScriptList'){ throw "expected ScriptList at $q got '$nm'" }
  $side = if($idx -lt $sideNames.Count){$sideNames[$idx]} else {"?list$idx"}
  [void]$lists.Add([pscustomobject]@{Index=$idx;Side=$side;Hdr=$q;Data=$q+10;End=$q+10+$sz;Size=$sz})
  $q=$q+10+$sz; $idx++
}
"PlayerScriptsList size=$($psl.Size)  ScriptLists=$($lists.Count)  sides=$($sideNames.Count)"
foreach($l in $lists){
  $mus = ([regex]::Matches([Text.Encoding]::ASCII.GetString($script:B,$l.Data,$l.Size),'[Mm]usic')).Count
  "  [{0,2}] {1,-26} {2,9}B  musicStrings={3}" -f $l.Index,$l.Side,$l.Size,$mus
}
if($ListIndex -lt 0){
  $hit = $lists | Where-Object { ([regex]::Matches([Text.Encoding]::ASCII.GetString($script:B,$_.Data,$_.Size),'[Mm]usic')).Count -gt 0 }
  if(-not $hit){ "NO LIST CONTAINS MUSIC STRINGS"; exit 0 }
  "---- lists containing music: " + (($hit|ForEach-Object{$_.Side}) -join ', ')
  $ListIndex = ($hit | Select-Object -First 1).Index
}
""
"===== TREE of list [$ListIndex] $($lists[$ListIndex].Side) ====="

$script:Out = New-Object System.Collections.ArrayList
function Walk([int]$hdr,[int]$depth){
  $id=U32 $hdr; $ver=U16 ($hdr+4); $sz=L32 ($hdr+6)
  $nm=$script:Names[[uint32]$id]; if(-not $nm){$nm="?$id"}
  $data=$hdr+10; $end=$data+$sz
  if($end -gt $script:B.Length){ throw "chunk $nm runs past EOF at $hdr" }
  $pad = '  ' * $depth
  $d = Read-Dict $data $end
  $kv = ($d.Pairs | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' '
  [void]$script:Out.Add(("{0}{1}[{2}] sz={3} {{{4}}}" -f $pad,$nm,$id,$sz,$kv))
  $q = $d.Next
  if($depth -lt $MaxDepth){
    while($q -lt $end){
      if($end - $q -lt 10){ break }
      $cid=U32 $q
      $cnm=$script:Names[[uint32]$cid]
      if(-not $cnm){ break }
      $csz=L32 ($q+6)
      if($csz -lt 0 -or ($q+10+$csz) -gt $end){ throw "bad child '$cnm' at $q (sz=$csz) inside $nm ending $end" }
      Walk $q ($depth+1)
      $q=$q+10+$csz
    }
  }
}
$L=$lists[$ListIndex]
Walk $L.Hdr 0
$script:Out -join "`n"
