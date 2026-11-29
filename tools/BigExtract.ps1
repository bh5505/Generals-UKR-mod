# BigExtract.ps1 - extracts .big archives (WW engine format, per BIGFileSystem.cpp)
# Format: "BIGF" | uint32 LE archiveSize | uint32 BE numFiles | uint32 BE firstEntryOffset
#         then per file: uint32 BE offset | uint32 BE size | null-terminated path
param(
  [Parameter(Mandatory=$true)][string]$BigPath,
  [Parameter(Mandatory=$true)][string]$OutDir,
  [string[]]$Only   # optional: only extract entries whose path contains any of these substrings
)
$ErrorActionPreference = 'Stop'

# PS 5.1 trap: an array CLI arg arrives COMMA-JOINED as a single element. Passing
#   -Only 'a.ini','b.ini'   from another PowerShell via  -File  binds $Only as
#   a 1-element array whose [0] is the literal string "a.ini,b.ini".
# The -like "*a.ini,b.ini*" match then finds nothing, and the tool reports
# "Extracted 0 of N entries" while exiting 0. That silently disabled the
# verification loop in Deploy-Mod.ps1 (it would have aborted every deploy at
# "UkraineUpgrade.ini missing from the pack"). Normalise before use.
if ($Only) {
  $split = New-Object System.Collections.Generic.List[string]
  foreach ($o in $Only) {
    if ($null -eq $o) { continue }
    foreach ($piece in ([string]$o -split ',')) {
      $t = $piece.Trim()
      if ($t -ne '') { $split.Add($t) }
    }
  }
  $Only = $split.ToArray()
  Write-Host ("Only filter: {0} pattern(s): {1}" -f $Only.Count, ($Only -join ' | '))
}

$fs = [System.IO.File]::OpenRead($BigPath)
$br = New-Object System.IO.BinaryReader($fs)
function ReadBE32($b) { $x = [uint32]$b[0]; $y = [uint32]$b[1]; $z = [uint32]$b[2]; $w = [uint32]$b[3]; [uint32](($x -shl 24) -bor (($y -shl 16) -band 0xFFFFFF) -bor (($z -shl 8) -band 0xFFFF) -bor ($w -band 0xFF)) }
$magic = $br.ReadBytes(4) | ForEach-Object { [char]$_ }
if (($magic -join '') -ne 'BIGF') { throw "Not a BIG file: $BigPath" }
$archiveSize = $br.ReadUInt32()
$numFiles = ReadBE32 $br.ReadBytes(4)
$firstEntry = ReadBE32 $br.ReadBytes(4)
Write-Host "BIG: $([System.IO.Path]::GetFileName($BigPath)) size=$archiveSize files=$numFiles firstEntry=$firstEntry"
$entries = @()
for ($i = 0; $i -lt $numFiles; $i++) {
  $off = ReadBE32 $br.ReadBytes(4)
  $sz  = ReadBE32 $br.ReadBytes(4)
  $bytes = @()
  do { $c = $br.ReadByte(); if ($c -ne 0) { $bytes += $c } } while ($c -ne 0)
  $path = [System.Text.Encoding]::ASCII.GetString($bytes)
  $entries += ,@($off, $sz, $path)
}
$extracted = 0
foreach ($e in $entries) {
  $off = $e[0]; $sz = $e[1]; $path = $e[2]
  if ($Only -and $Only.Count -gt 0) {
    $match = $false
    foreach ($o in $Only) { if ($path -like "*$o*") { $match = $true; break } }
    if (-not $match) { continue }
  }
  $safe = ($path -replace '/', '\')
  foreach ($ch in ([System.IO.Path]::GetInvalidFileNameChars() | Where-Object { $_ -ne '\' })) { $safe = $safe -replace [regex]::Escape($ch.ToString()), '_' }
  $dest = Join-Path $OutDir $safe
  $dir = Split-Path $dest -Parent
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $fs.Seek($off, 'Begin') | Out-Null
  $data = $br.ReadBytes([int]$sz)
  [System.IO.File]::WriteAllBytes($dest, $data)
  $extracted++
}
$fs.Close()
Write-Host "Extracted $extracted of $($entries.Count) entries to $OutDir"
