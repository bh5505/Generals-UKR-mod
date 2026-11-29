# BigHlodNames.ps1 - list every HMODEL_HEADER in a .big with its name + owning entry.
param(
  [Parameter(Mandatory=$true)][string]$BigPath,
  [int]$MaxHits = 8000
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
$off = New-Object 'long[]' $numFiles
$sz = New-Object 'long[]' $numFiles
$paths = New-Object 'string[]' $numFiles
$ord = New-Object 'int[]' $numFiles
for ($i = 0; $i -lt $numFiles; $i++) {
  $o = ReadBE32 $br.ReadBytes(4)
  $s2 = ReadBE32 $br.ReadBytes(4)
  $bytes = New-Object System.Collections.Generic.List[byte]
  do { $c = $br.ReadByte(); if ($c -ne 0) { $bytes.Add([byte]$c) } } while ($c -ne 0)
  $off[$i] = [int64]$o
  $sz[$i] = [int64]$s2
  $paths[$i] = [System.Text.Encoding]::ASCII.GetString($bytes.ToArray())
  $ord[$i] = $i
}
# sort indices by offset
$ord = @($ord | Sort-Object { $off[$_] })
$sortedOff = New-Object 'long[]' $numFiles
for ($i = 0; $i -lt $numFiles; $i++) { $sortedOff[$i] = $off[$ord[$i]] }

function OwnerOf([long]$idx) {
  # last entry with sortedOff <= idx
  $lo = 0; $hi = $script:numFiles - 1; $last = -1
  while ($lo -le $hi) {
    $mid = [int](($lo + $hi) / 2)
    if ($script:sortedOff[$mid] -le $idx) { $last = $mid; $lo = $mid + 1 } else { $hi = $mid - 1 }
  }
  if ($last -ge 0) {
    $ei = $script:ord[$last]
    if ($idx -lt ($off[$ei] + $sz[$ei])) { return $paths[$ei] }
  }
  return '???'
}

$fs.Position = 0
$all = $br.ReadBytes([int64]$fs.Length)
$fs.Close()
$s = [System.Text.Encoding]::GetEncoding(28591).GetString($all)
# HMODEL_HEADER chunk signature: 01 07 00 00 28 00 00 00
$sig = [string][char]1 + [char]3 + [char]0 + [char]0 + [char]38 + [char]0 + [char]0 + [char]0
$found = 0
$pos = 0
$out = New-Object System.Collections.Generic.List[string]
while (($idx = $s.IndexOf($sig, $pos, [System.StringComparison]::Ordinal)) -ge 0 -and $found -lt $MaxHits) {
  $nameOff = $idx + 16
  $raw = $s.Substring($nameOff, 16)
  $cut = $raw.IndexOf([char]0)
  $nm = if ($cut -ge 0) { $raw.Substring(0, $cut) } else { $raw }
  $hr = $s.Substring($nameOff + 16, 16)
  $hcut = $hr.IndexOf([char]0)
  $hn = if ($hcut -ge 0) { $hr.Substring(0, $hcut) } else { $hr }
  $out.Add("$nm | $hn | $(OwnerOf ([long]$idx))")
  $found++
  $pos = $idx + 1
}
$out | ForEach-Object { Write-Output $_ }
Write-Output "total HMODEL headers: $found"

