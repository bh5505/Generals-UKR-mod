# BigFindString.ps1 - find ASCII string occurrences in a .big, mapped to owning directory entry.
param(
  [Parameter(Mandatory=$true)][string]$BigPath,
  [Parameter(Mandatory=$true)][string]$Needle,
  [int]$MaxHits = 100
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
$entries = New-Object System.Collections.Generic.List[object]
for ($i = 0; $i -lt $numFiles; $i++) {
  $off = ReadBE32 $br.ReadBytes(4)
  $sz  = ReadBE32 $br.ReadBytes(4)
  $bytes = New-Object System.Collections.Generic.List[byte]
  do { $c = $br.ReadByte(); if ($c -ne 0) { $bytes.Add([byte]$c) } } while ($c -ne 0)
  $path = [System.Text.Encoding]::ASCII.GetString($bytes.ToArray())
  $entries.Add([pscustomobject]@{ Off = $off; Sz = $sz; Path = $path })
}
$fs.Position = 0
$all = $br.ReadBytes([int64]$fs.Length)
$fs.Close()
$s = [System.Text.Encoding]::GetEncoding(28591).GetString($all)
$found = 0
# search each case variant of the needle, dedupe offsets
$variants = @($Needle.ToUpper(), $Needle.ToLower())
$seen = @{}
foreach ($v in $variants) {
  $pos = 0
  while (($idx = $s.IndexOf($v, $pos, [System.StringComparison]::Ordinal)) -ge 0 -and $found -lt $MaxHits) {
    if (-not $seen.ContainsKey($idx)) {
      $seen[$idx] = $true
      $owner = '???'
      foreach ($e in $entries) {
        if ($idx -ge $e.Off -and $idx -lt ($e.Off + $e.Sz)) { $owner = "$($e.Path) (rel={0})" -f ($idx - $e.Off); break }
      }
      $ctxStart = [Math]::Max(0, $idx - 12)
      $ctxLen = [Math]::Min(40, $s.Length - $ctxStart)
      $ctx = $s.Substring($ctxStart, $ctxLen) -replace '[^\x20-\x7E]', '.'
      Write-Output ("{0,10}  {1}  | {2}" -f $idx, $ctx, $owner)
      $found++
    }
    $pos = $idx + 1
  }
}
Write-Output "total hits: $found (of $($entries.Count) entries, $([int64]$all.Length) bytes)"
