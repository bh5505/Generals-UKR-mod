# BigExtraEntries.ps1 - keep reading .big directory entries past the declared count.
param(
  [Parameter(Mandatory=$true)][string]$BigPath,
  [int]$Extra = 20000
)
$ErrorActionPreference = 'Stop'
$fs = [System.IO.File]::OpenRead($BigPath)
$br = New-Object System.IO.BinaryReader($fs)
function ReadBE32($b) { $x = [uint32]$b[0]; $y = [uint32]$b[1]; $z = [uint32]$b[2]; $w = [uint32]$b[3]; [uint32](($x -shl 24) -bor (($y -shl 16) -band 0xFFFFFF) -bor (($z -shl 8) -band 0xFFFF) -bor ($w -band 0xFF)) }
$magic = $br.ReadBytes(4) | ForEach-Object { [char]$_ }
if (($magic -join '') -ne 'BIGF') { throw "Not a BIG file: $BigPath" }
[void]$br.ReadUInt32()
$numFiles = ReadBE32 $br.ReadBytes(4)
[void]$br.ReadUInt32()
$total = 0
$good = 0
$bad = 0
$lastGoodPos = 0
while ($true) {
  $startPos = $fs.Position
  $offBytes = $br.ReadBytes(8)
  if ($offBytes.Count -lt 8) { break }
  $off = ReadBE32 $offBytes[0..3]
  $sz = ReadBE32 $offBytes[4..7]
  $bytes = New-Object System.Collections.Generic.List[byte]
  $pathOk = $true
  for ($k = 0; $k -lt 260; $k++) {
    $c = $br.ReadByte()
    if ($c -eq 0) { break }
    if ($c -lt 32 -or $c -gt 126) { $pathOk = $false; continue }
    $bytes.Add([byte]$c)
  }
  $plausible = $pathOk -and ($off -gt 0) -and ($off -lt [uint32]2000000000) -and ($sz -lt [uint32]200000000)
  $total++
  if ($plausible) {
    $good++
    $lastGoodPos = $startPos
    $path = [System.Text.Encoding]::ASCII.GetString($bytes.ToArray())
    if ($total -le $numFiles + 30 -or $path -like '*UBCmdHQ*' -or $path -like '*Ukr*') {
      Write-Output ("{0,6}  off={1,10} sz={2,8}  {3}" -f $total, $off, $sz, $path)
    }
  } else {
    $bad++
    if ($total -gt $numFiles) {
      Write-Output ("STOPS at entry {0} (pos {1}) - implausible; declared={2}" -f $total, $startPos, $numFiles)
      break
    }
  }
  if ($total -gt $numFiles + $Extra) { break }
}
Write-Output ("total read: {0}, plausible: {1}, bad: {2}, declared: {3}" -f $total, $good, $bad, $numFiles)
