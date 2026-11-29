# BigIndex.ps1 - parse a .big archive's directory ONCE and write a plain text list
# of every entry path, one per line. Reliable: mirrors the format BigExtract reads.
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [Parameter(Mandatory=$true)][string]$Out
)
$ErrorActionPreference = 'Stop'
$fs = [System.IO.File]::OpenRead($Big)
$br = New-Object System.IO.BinaryReader($fs)
$magic = $br.ReadBytes(4)
if ([System.Text.Encoding]::ASCII.GetString($magic) -ne 'BIGF') { throw "not a BIG: $Big" }
$null = $br.ReadUInt32()
function BE32([byte[]]$a) { $x=[uint32]$a[0];$y=[uint32]$a[1];$z=[uint32]$a[2];$w=[uint32]$a[3]; [uint32](($x -shl 24) -bor (($y -shl 16) -band 0xFFFFFF) -bor (($z -shl 8) -band 0xFFFF) -bor ($w -band 0xFF)) }
$numFiles = BE32 $br.ReadBytes(4)
$null = BE32 $br.ReadBytes(4)
$lines = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $numFiles; $i++) {
  $off = BE32 $br.ReadBytes(4)
  $sz = BE32 $br.ReadBytes(4)
  $bytes = New-Object System.Collections.Generic.List[byte]
  do { $c = $br.ReadByte(); if ($c -ne 0) { $bytes.Add([byte]$c) } } while ($c -ne 0)
  $path = [System.Text.Encoding]::ASCII.GetString($bytes.ToArray())
  $lines.Add($path + "`t" + $off + "`t" + $sz)
}
$fs.Close()
[System.IO.File]::WriteAllLines($Out, $lines, (New-Object System.Text.UTF8Encoding($false)))
"$Big -> $Out  ($($lines.Count) entries)"
