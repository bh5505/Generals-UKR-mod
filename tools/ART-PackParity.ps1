# ART-PackParity.ps1 - prove whether the star-bearing textures in the .big packs match the ship
# tree on disk, by extracting each entry and hashing it. Never by timestamp.
#
# format (verified against mod\dist\UkraineMod.big): "BIGF" | u32 LE archiveSize |
#   u32 BE numFiles | u32 BE firstEntry | entry table, each entry u32 BE offset | u32 BE size |
#   NUL-terminated name. In this archive the table begins immediately after the 16-byte header.
param(
  [string]$DistBig = 'C:\Users\libby\Default Project\mod\dist\UkraineMod.big',
  [string]$InstBig = 'C:\Users\libby\Default Project\mod\dist\UkraineMod.big',
  [string]$TexDir  = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
)
$ErrorActionPreference = 'Stop'
$names = @('ukr_cb_small.tga','ukr_cb_logo.tga','ukr_ui_factionpage.tga')

function BE32([byte[]]$b, [int]$o) { return ([int]$b[$o]*16777216 + [int]$b[$o+1]*65536 + [int]$b[$o+2]*256 + [int]$b[$o+3]) }

function Get-Index([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  if ([Text.Encoding]::ASCII.GetString($b,0,4) -ne 'BIGF') { throw "not BIGF: $path" }
  $num = BE32 $b 8
  $entries = New-Object System.Collections.Generic.List[object]
  $p = 16
  for ($i=0; $i -lt $num; $i++) {
    $off = BE32 $b $p; $sz = BE32 $b ($p+4); $p += 8
    $e = [Array]::IndexOf($b, [byte]0, $p)
    if ($e -lt 0) { break }
    $name = [Text.Encoding]::ASCII.GetString($b, $p, $e-$p)
    $p = $e + 1
    $entries.Add([PSCustomObject]@{ Name=$name; Off=$off; Size=$sz })
  }
  return @{ Bytes=$b; Entries=$entries }
}

function HashMd5([byte[]]$d) {
  $md5 = [System.Security.Cryptography.MD5]::Create()
  return ([BitConverter]::ToString($md5.ComputeHash($d))).Replace('-','')
}

foreach ($big in @(@('dist', $DistBig), @('installed', $InstBig))) {
  $label = $big[0]; $path = $big[1]
  Write-Output ("`n=== {0}  {1}" -f $label, $path)
  if (-not (Test-Path $path)) { Write-Output '  MISSING'; continue }
  $fi = Get-Item $path
  Write-Output ("  {0:N0} B   mtime {1}" -f $fi.Length, $fi.LastWriteTime)
  $idx = Get-Index $path
  Write-Output ("  entries parsed: {0}" -f $idx.Entries.Count)
  foreach ($n in $names) {
    $hit = $idx.Entries | Where-Object { $_.Name -like "*$n" } | Select-Object -First 1
    if (-not $hit) { Write-Output ("    {0,-24} NOT IN PACK" -f $n); continue }
    $bytes = New-Object 'byte[]' ([int]$hit.Size)
    [Array]::Copy($idx.Bytes, [int]$hit.Off, $bytes, 0, [int]$hit.Size)
    $ph = HashMd5 $bytes
    $diskPath = Join-Path $TexDir $n
    $dh = 'n/a'
    if (Test-Path $diskPath) { $dh = HashMd5 ([IO.File]::ReadAllBytes($diskPath)) }
    $verdict = if ($ph -eq $dh) { 'MATCHES disk' } else { 'DIFFERS from disk' }
    Write-Output ("    {0,-24} pack {1}  {2,10:N0} B  [{3}]" -f $n, $ph, $bytes.Length, $verdict)
    Write-Output ("    {0,-24} disk {1}  {2,10:N0} B" -f '', $dh, (Get-Item $diskPath).Length)
  }
}


