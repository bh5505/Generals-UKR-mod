# probe-big-music.ps1 - READ ONLY. List entries of a SAGE .big archive, optionally extract one.
# BIGF is BIG-ENDIAN: [4 magic][u32 archiveSize][u32 fileCount][entries...]
#   entry = [u32 offset][u32 size][u8 nameLen][ascii name]
# Writes only into -OutDir. Never touches the game install.
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [string]$Extract = '',
  [string]$OutDir = ''
)
$ErrorActionPreference='Stop'
if(-not (Test-Path $Big)){ throw "no such big: $Big" }
$fs=[IO.File]::OpenRead($Big)
try{
  $br=New-Object IO.BinaryReader($fs)
  $magic=$br.ReadBytes(4)
  if([Text.Encoding]::ASCII.GetString($magic) -ne 'BIGF'){ throw 'not a BIGF' }
  # big-endian reads
  function BE32([IO.BinaryReader]$r){
    $x=$r.ReadBytes(4); [Array]::Reverse($x); return [BitConverter]::ToUInt32($x,0)
  }
  $archSize=BE32 $br
  $count=BE32 $br
  "archive : $Big"
  "size    : $archSize"
  "entries : $count"
  $ents=New-Object System.Collections.ArrayList
  for($i=0;$i -lt $count;$i++){
    $off=BE32 $br; $sz=BE32 $br; $nl=$br.ReadByte()
    $nm=[Text.Encoding]::ASCII.GetString($br.ReadBytes($nl))
    [void]$ents.Add([pscustomobject]@{Offset=$off;Size=$sz;Name=$nm})
  }
  foreach($e in $ents){ "  {0,10}  {1}" -f $e.Size,$e.Name }
  if($Extract){
    $hit=$ents | Where-Object { $_.Name -like $Extract } | Select-Object -First 1
    if(-not $hit){ throw "entry not found: $Extract" }
    if(-not $OutDir){ $OutDir = Join-Path $env:TEMP 'big-out' }
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
    $dst=Join-Path $OutDir ([IO.Path]::GetFileName($hit.Name))
    $fs.Position=$hit.Offset
    $buf=New-Object byte[] $hit.Size
    $read=0
    while($read -lt $hit.Size){ $n=$fs.Read($buf,$read,$hit.Size-$read); if($n -le 0){break}; $read+=$n }
    [IO.File]::WriteAllBytes($dst,$buf)
    "EXTRACTED $($hit.Name) ($($hit.Size) B) -> $dst"
  }
} finally { $fs.Dispose() }
