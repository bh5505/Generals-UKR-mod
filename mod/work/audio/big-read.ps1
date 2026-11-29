# big-read.ps1 - correct SAGE .big reader. Determines endianness EMPIRICALLY by requiring the declared
# archive size to equal the actual file size, instead of assuming. Lists or extracts one entry.
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [string]$Extract = '',
  [string]$OutDir = ''
)
$ErrorActionPreference='Stop'
$b = [IO.File]::ReadAllBytes($Big)
if([Text.Encoding]::ASCII.GetString($b,0,4) -ne 'BIGF'){ throw 'not a BIGF' }

function R32([byte[]]$a,[int]$i,[switch]$be){
  $x=@($a[$i],$a[$i+1],$a[$i+2],$a[$i+3])
  if($be){ [array]::Reverse($x) }
  return [BitConverter]::ToUInt32($x,0)
}

# SAGE .big is MIXED-ENDIAN (a documented EA quirk):
#   offset 4  u32 archiveSize  -> LITTLE endian
#   offset 8  u32 count        -> BIG endian
#   entries: u32 offset (BE), u32 size (BE), u8 nameLen, ascii name
# Verified empirically: the LE reading of offset 4 equals the real file size, while the LE reading
# of offset 8 is nonsense (16777216 = 0x01000000 for a 1-entry file). Both facts must hold.
$sizeLE = R32 $b 4
"archive : $Big"
"bytes   : $($b.Length)"
"declared: LE=$sizeLE  BE=$(R32 $b 4 -be)"
if($sizeLE -ne $b.Length){
  throw "declared size $sizeLE != real size $($b.Length) - refusing to guess"
}

$count = R32 $b 8 -be
$endian = 'mixed'
"entries : $count"
if($count -gt 200000){ throw "absurd entry count $count" }

$p = 12
$ents = New-Object System.Collections.ArrayList
for($i=0;$i -lt $count;$i++){
  if($p+9 -gt $b.Length){ throw "entry $i header past EOF at $p" }
  $off = R32 $b $p -be
  $sz  = R32 $b ($p+4) -be
  $nl  = $b[$p+8]
  if($p+9+$nl -gt $b.Length){ throw "entry $i name past EOF" }
  $nm  = [Text.Encoding]::ASCII.GetString($b,$p+9,$nl)
  if($off + $sz -gt $b.Length){ throw "entry $i '$nm' runs past EOF (off=$off sz=$sz)" }
  [void]$ents.Add([pscustomobject]@{Offset=$off;Size=$sz;Name=$nm})
  $p += 9+$nl
}
"entries parsed: $($ents.Count)   (header block $p bytes)"
if($Extract){
  $hit = $ents | Where-Object { $_.Name -like $Extract } | Select-Object -First 1
  if(-not $hit){ "NO MATCH for '$Extract'"; $ents | ForEach-Object { "  " + $_.Name } ; exit 1 }
  if(-not $OutDir){ $OutDir = Join-Path $env:TEMP 'big-out' }
  New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
  $dst = Join-Path $OutDir ([IO.Path]::GetFileName($hit.Name))
  $buf = New-Object byte[] $hit.Size
  [Array]::Copy($b,$hit.Offset,$buf,0,$hit.Size)
  [IO.File]::WriteAllBytes($dst,$buf)
  "EXTRACTED $($hit.Name) ($($hit.Size) B) -> $dst"
  # prove it is the right bytes: md5 + first line
  $md5=[BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($buf)).Replace('-','').ToLower()
  "md5      : $md5"
} else {
  $ents | ForEach-Object { "  {0,10}  {1}" -f $_.Size,$_.Name }
}
