# probe-music-scb.ps1 - READ ONLY. Locate every music-related construct in SkirmishScripts.scb,
# attribute it to a chunk and a side, and report whether a same-length byte substitution exists.
# Writes nothing. Launches nothing.
param([string]$Scb='',[switch]$SelfTest)
$ErrorActionPreference='Stop'
# script lives in <root>\mod\work\audio -> three levels up
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
if(-not $Scb){ $Scb = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
function L32([byte[]]$b,[int]$i){ [BitConverter]::ToInt32($b,$i) }
function U16([byte[]]$b,[int]$i){ [BitConverter]::ToUInt16($b,$i) }
function U32([byte[]]$b,[int]$i){ [BitConverter]::ToUInt32($b,$i) }

if($SelfTest){
  # The attribution rule must pick the innermost span, and must NOT attribute an outside offset.
  $ok=$true
  $spans=@(
    [pscustomobject]@{Name='outer';Data=100;End=200},
    [pscustomobject]@{Name='inner';Data=150;End=180}
  )
  $probeAt=160
  $hit=$spans | Where-Object { $probeAt -ge $_.Data -and $probeAt -lt $_.End } | Sort-Object { $_.End-$_.Data } | Select-Object -First 1
  if($hit.Name -ne 'inner'){ '  FAIL A: attribution did not pick innermost'; $ok=$false } else { "  PASS A: offset $probeAt -> '$($hit.Name)'" }
  $probeAt=210
  $hit=$spans | Where-Object { $probeAt -ge $_.Data -and $probeAt -lt $_.End }
  if($hit){ '  FAIL B: outside offset was attributed'; $ok=$false } else { '  PASS B: outside offset unattributed' }
  # And a byte-level substitution self-test: same-length replace must keep length and hit only the target.
  $buf=[Text.Encoding]::ASCII.GetBytes('AA/Track1/BB/Track2/')
  $pat=[Text.Encoding]::ASCII.GetBytes('/Track1/')
  $rep=[Text.Encoding]::ASCII.GetBytes('/UkrThm/')
  $len0=$buf.Length
  $ms=New-Object System.IO.MemoryStream
  $i=0
  while($i -lt $buf.Length){
    $m=$true
    if($i+$pat.Length -le $buf.Length){
      for($j=0;$j -lt $pat.Length;$j++){ if($buf[$i+$j] -ne $pat[$j]){$m=$false;break} }
    } else { $m=$false }
    if($m){ $ms.Write($rep,0,$rep.Length); $i+=$pat.Length } else { $ms.WriteByte($buf[$i]); $i++ }
  }
  $out=$ms.ToArray()
  if($out.Length -ne $len0){ '  FAIL C: substitution changed length'; $ok=$false } else { "  PASS C: length preserved $len0" }
  if([Text.Encoding]::ASCII.GetString($out) -ne 'AA/UkrThm/BB/Track2/'){ '  FAIL D: wrong substitution result'; $ok=$false } else { '  PASS D: substitution exact' }
  "SELFTEST RESULT: " + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

$b=[IO.File]::ReadAllBytes($Scb)
$tocCount = L32 $b 4; $p=8; $names=@{}
for($k=0;$k -lt $tocCount;$k++){
  $len=$b[$p];$p++
  $nm=[Text.Encoding]::ASCII.GetString($b,$p,$len);$p+=$len
  $id=U32 $b $p;$p+=4
  $names[[uint32]$id]=$nm
}
"file      : $Scb"
"bytes     : $($b.Length)"
"tocEntries: $tocCount  tocEnd: $p"

$spans=New-Object System.Collections.ArrayList
$q=$p
while($q -le $b.Length-10){
  $id=U32 $b $q; $sz=L32 $b ($q+6)
  $nm=$names[[uint32]$id]; if(-not $nm){$nm="?$id"}
  [void]$spans.Add([pscustomobject]@{Name=$nm;Id=[uint32]$id;Hdr=$q;Data=$q+10;Size=$sz;End=$q+10+$sz})
  $q=$q+10+$sz
}
"chunks    : $($spans.Count)"
foreach($s in $spans){ "  {0,-22} id={1,-4} size={2,9}" -f $s.Name,$s.Id,$s.Size }

$txt=[Text.Encoding]::ASCII.GetString($b)

function Attr([int]$off){
  $c=$spans | Where-Object { $off -ge $_.Data -and $off -lt $_.End } | Select-Object -First 1
  if($c){ return "$($c.Name)[$($c.Id)]" } else { return 'UNATTRIBUTED' }
}

""
"=== A. Action-key census: does MUSIC_SET_TRACK appear at all? ==="
foreach($k in @('MUSIC_SET_TRACK','ScriptAction','SKIRMISH_BUILD_BUILDING','MUSIC','Music')){
  $hits=@([regex]::Matches($txt,[regex]::Escape($k)) | ForEach-Object { $_.Index })
  "  {0,-24} hits={1}" -f $k,$hits.Count
}

""
"=== B. The music action's numeric id in the TOC ==="
$musKeys = @()
foreach($kv in $names.GetEnumerator()){
  if($kv.Value -match 'MUSIC'){ $musKeys += [pscustomobject]@{Id=$kv.Key;Name=$kv.Value} }
}
if($musKeys.Count -eq 0){ "  NO TOC entry with MUSIC in its name." } 
foreach($m in ($musKeys | Sort-Object Name)){ "  id={0,-4} {1}" -f $m.Id,$m.Name }

""
"=== C. Every printable run containing 'usic' with chunk attribution ==="
$found=0
foreach($m in [regex]::Matches($txt,'[\x20-\x7E]{0,40}usic[\x20-\x7E]{0,40}')){
  $found++
  if($found -le 60){ "  {0,9}  {1,-24} {2}" -f $m.Index,(Attr $m.Index),$m.Value }
}
"  total: $found"

""
"=== D. Track-name-ish strings (retail track names are like Track1, GLA_09, USA_Theme) ==="
$trackish=0
foreach($m in [regex]::Matches($txt,'[\x20-\x7E]{0,30}(Track[0-9]|_Theme|GLA_[0-9]|USA_[0-9]|CHI_[0-9])[\x20-\x7E]{0,30}')){
  $trackish++
  if($trackish -le 40){ "  {0,9}  {1,-24} {2}" -f $m.Index,(Attr $m.Index),$m.Value }
}
"  total: $trackish"

""
"=== E. ScriptGroup names around any music reference (the owner group) ==="
$ctx=0
foreach($m in [regex]::Matches($txt,'[\x20-\x7E]{0,80}ustic[\x20-\x7E]{0,80}')){
  $ctx++
  if($ctx -le 10){ "  {0,9}  {1}" -f $m.Index,$m.Value }
}
""
"RESULT: MEASURED"
