# Big-ListAndExtract.ps1 - list entries in a BIGF archive, and extract chosen ones.
# BIGF layout (verified against the archives this project ships):
#   "BIGF" | u32 size | u32 entryCount | u32 dataStart | then per entry:
#   u32 offset | u32 size | NUL-terminated ASCII path
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [string]$Want = '',          # ;-delimited exact paths, or substring match if -Match
  [switch]$Match,
  [string]$OutDir = '',
  [int]$Limit = 40
)
$ErrorActionPreference = 'Stop'
$bytes = [System.IO.File]::ReadAllBytes($Big)
function BE32([byte[]]$a, [int]$i) {
  [uint32]((([uint32]$a[$i]) -shl 24) -bor (([uint32]$a[$i+1]) -shl 16) -bor (([uint32]$a[$i+2]) -shl 8) -bor ([uint32]$a[$i+3]))
}
if ([System.Text.Encoding]::ASCII.GetString($bytes, 0, 4) -ne 'BIGF') { throw 'not a BIGF archive' }
$n = [int](BE32 $bytes 8)
$dataStart = [int](BE32 $bytes 12)
$i = 16
$all = @()
for ($k = 0; $k -lt $n; $k++) {
  $off = [int](BE32 $bytes $i); $sz = [int](BE32 $bytes ($i + 4)); $i += 8
  $j = $i; while ($bytes[$j] -ne 0) { $j++ }
  $nm = [System.Text.Encoding]::ASCII.GetString($bytes, $i, $j - $i); $i = $j + 1
  $all += [pscustomobject]@{ Path = $nm; Off = $off; Size = $sz }
}
Write-Host ("archive: {0}  entries={1}" -f (Split-Path $Big -Leaf), $n)
if (-not $Want) {
  $all | Select-Object -First $Limit | ForEach-Object { Write-Host ("  {0,10}  {1}" -f $_.Size, $_.Path) }
  exit 0
}
$targets = @()
foreach ($wItem in ($Want -split ';')) {
  $wt = $wItem.Trim(); if (-not $wt) { continue }
  if ($Match) { $targets += $all | Where-Object { $_.Path -like "*$wt*" } }
  else { $targets += $all | Where-Object { $_.Path -eq $wt } }
}
if (-not $targets) { Write-Host 'NO MATCHES'; exit 1 }
if (-not $OutDir) { $targets | ForEach-Object { Write-Host ("  {0,10}  {1}" -f $_.Size, $_.Path) }; exit 0 }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
foreach ($t in $targets) {
  $flat = ($t.Path -replace '[\\/]', '_')
  $dest = Join-Path $OutDir $flat
  $buf = New-Object byte[] $t.Size
  # Offsets in a BIGF TOC are ABSOLUTE from the start of the file, NOT relative to dataStart.
  # Getting this wrong shifts every extracted file by 16 bytes, which silently corrupts them
  # (measured: Water.ini came out containing Weapon blocks, fields truncated mid-name).
  [Array]::Copy($bytes, $t.Off, $buf, 0, $t.Size)
  [System.IO.File]::WriteAllBytes($dest, $buf)
  Write-Host ("  HIT {0,10}  {1}" -f $t.Size, $t.Path)
}
