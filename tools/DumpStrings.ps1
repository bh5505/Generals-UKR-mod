# DumpStrings.ps1 - pull the assertion / diagnostic text out of a (full) minidump.
# Scans memory image for diagnostic keywords and prints the surrounding printable text.
param(
  [Parameter(Mandatory=$true)][string]$Dmp,
  [string]$Keywords = 'ASSERT,ASSERTION,assertion failed,DEBUG_CRASH,FATAL,.w3d,.W3D',
  [int]$ChunkMB = 8,
  [int]$Context = 160,
  [int]$Max = 60
)
$ErrorActionPreference = 'Stop'
$kws = $Keywords -split ','
$fs = [System.IO.File]::OpenRead($Dmp)
$len = $fs.Length
$bufSize = $ChunkMB * 1MB
$buf = New-Object byte[] ($bufSize + 4096)
$seen = @{}
$found = 0
$enc = [System.Text.Encoding]::GetEncoding(28591)  # Latin1: byte<->char 1:1

$offset = 0
while ($offset -lt $len -and $found -lt $Max) {
  $fs.Position = $offset
  $read = $fs.Read($buf, 0, $bufSize)
  if ($read -le 0) { break }
  $s = $enc.GetString($buf, 0, $read)
  foreach ($kw in $kws) {
    $kw = $kw.Trim()
    if (-not $kw) { continue }
    $idx = 0
    while ($found -lt $Max) {
      $idx = $s.IndexOf($kw, $idx, [System.StringComparison]::OrdinalIgnoreCase)
      if ($idx -lt 0) { break }
      $st = [Math]::Max(0, $idx - $Context)
      $en = [Math]::Min($s.Length, $idx + $kw.Length + $Context)
      $frag = $s.Substring($st, $en - $st)
      # keep only printable runs
      $clean = ($frag.ToCharArray() | ForEach-Object { if ([int]$_ -ge 32 -and [int]$_ -lt 127) { $_ } else { ' ' } }) -join ''
      $clean = ($clean -replace '\s{2,}', ' ').Trim()
      if ($clean.Length -ge 20 -and -not $seen.ContainsKey($clean)) {
        $seen[$clean] = 1
        $found++
        '[{0}] {1}' -f $kw, $clean
      }
      $idx += $kw.Length
      if ($idx -ge $s.Length) { break }
    }
  }
  # overlap so strings spanning chunk boundaries are still caught
  $offset += ($read - 512)
  if ($read -lt $bufSize) { break }
}
$fs.Close()
"--- $found distinct diagnostic fragments from $(Split-Path $Dmp -Leaf) ---"
