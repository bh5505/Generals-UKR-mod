# extract-entries.ps1 -- pull named entries out of a BIGF archive. Read-only on the archive.
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [Parameter(Mandatory=$true)][string[]]$Wants,
  [Parameter(Mandatory=$true)][string]$OutDir
)
$ErrorActionPreference = 'Stop'
$Wants = @($Wants | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$bytes = [System.IO.File]::ReadAllBytes($Big)
function BE32([byte[]]$a, [int]$i) { [uint32](([uint32]$a[$i] -shl 24) -bor ([uint32]$a[$i+1] -shl 16) -bor ([uint32]$a[$i+2] -shl 8) -bor [uint32]$a[$i+3]) }
if ([System.Text.Encoding]::ASCII.GetString($bytes,0,4) -ne 'BIGF') { throw 'not a BIGF archive' }
$n = [int](BE32 $bytes 8)
$i = 16
$all = @{}
for ($k = 0; $k -lt $n; $k++) {
  $off = [int](BE32 $bytes $i); $sz = [int](BE32 $bytes ($i+4)); $i += 8
  $j = $i; while ($bytes[$j] -ne 0) { $j++ }
  $nm = [System.Text.Encoding]::ASCII.GetString($bytes, $i, $j - $i); $i = $j + 1
  $all[$nm] = @{ Off = $off; Size = $sz }
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$hit = 0; $miss = 0
foreach ($w in $Wants) {
  if ($all.ContainsKey($w)) {
    $e = $all[$w]
    $leaf = [IO.Path]::GetFileName($w)
    $dest = Join-Path $OutDir $leaf
    $buf = New-Object 'byte[]' $e.Size
    [Array]::Copy($bytes, $e.Off, $buf, 0, $e.Size)
    [IO.File]::WriteAllBytes($dest, $buf)
    "OK`t$w`t$($e.Size)`t$dest"
    $hit++
  } else {
    "MISS`t$w"
    $miss++
  }
}
"extracted=$hit missing=$miss"
