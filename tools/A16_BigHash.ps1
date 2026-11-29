# A16_BigHash.ps1 - compare a source file against the copy inside a .big, by SHA256, without extracting.
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [Parameter(Mandatory=$true)][string]$Src,
  [Parameter(Mandatory=$true)][string]$EntryPath
)
$ErrorActionPreference='Stop'
function HashBytes([byte[]]$d){ (([System.Security.Cryptography.SHA256]::Create().ComputeHash($d)) | ForEach-Object { '{0:x2}' -f $_ }) -join '' }

$srcBytes=[System.IO.File]::ReadAllBytes($Src)
$srcHash=HashBytes $srcBytes

$fs=[System.IO.File]::OpenRead($Big)
$br=New-Object System.IO.BinaryReader($fs)
function ReadBE32([byte[]]$b){ [uint32]( ([uint32]$b[0] -shl 24) -bor ([uint32]$b[1] -shl 16) -bor ([uint32]$b[2] -shl 8) -bor [uint32]$b[3] ) }
$magic=[System.Text.Encoding]::ASCII.GetString($br.ReadBytes(4))
if($magic -ne 'BIGF'){ throw "not a BIG" }
[void]$br.ReadUInt32()
$numFiles=ReadBE32 $br.ReadBytes(4)
[void](ReadBE32 $br.ReadBytes(4))

$found=$null
for($i=0;$i -lt $numFiles;$i++){
  $off=ReadBE32 $br.ReadBytes(4)
  $sz =ReadBE32 $br.ReadBytes(4)
  $bytes=New-Object System.Collections.Generic.List[byte]
  do{ $c=$br.ReadByte(); if($c -ne 0){$bytes.Add($c)} }while($c -ne 0)
  $p=[System.Text.Encoding]::ASCII.GetString($bytes.ToArray())
  if($p -ieq $EntryPath){ $found=@{Off=$off;Sz=$sz;Path=$p}; break }
}
"source      : $Src"
"source len  : $($srcBytes.Length)"
"source sha  : $($srcHash.Substring(0,32))..."
if(-not $found){ "BIG entry   : NOT FOUND ($EntryPath)"; $fs.Close(); exit 1 }
"BIG entry   : $($found.Path)"
"BIG off/sz  : $($found.Off) / $($found.Sz)"
$fs.Seek([int64]$found.Off,'Begin') | Out-Null
$bigBytes=$br.ReadBytes([int]$found.Sz)
$fs.Close()
$bigHash=HashBytes $bigBytes
"BIG sha     : $($bigHash.Substring(0,32))..."
''
if($srcHash -eq $bigHash){ "RESULT: IDENTICAL - the shipped copy is byte-for-byte the source file" }
else { "RESULT: DIFFERENT - the shipped copy is NOT the source file (deploy is stale)" }
