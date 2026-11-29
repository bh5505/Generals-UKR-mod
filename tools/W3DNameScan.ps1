# W3DNameScan.ps1 - byte-scan a binary for NUL-terminated ASCII names, classify chunk context
# usage: W3DNameScan.ps1 -Path <file> -Names 'UBBARRACKS','UBBARRKS'
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [Parameter(Mandatory=$true)][string[]]$Names,
  [string[]]$LooseNames = @()
)
$ErrorActionPreference = 'Stop'
# shell may merge comma lists into one arg; normalize
$Names = @(($Names | ForEach-Object { $_ -split ',' }) | Where-Object { $_ -ne '' })
$LooseNames = @(($LooseNames | ForEach-Object { $_ -split ',' }) | Where-Object { $_ -ne '' })
$ids = @{ 0x701='HLOD_HDR'; 0x1F='MESH_HDR3'; 0x704='HLOD_SUB'; 0x201='ANIM_HDR'; 0x301='HMODEL_HDR'; 0x101='HIER_HDR'; }
$b = [System.IO.File]::ReadAllBytes($Path)
"file: $Path  ($($b.Length) bytes)"
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
foreach ($nm in $Names) {
  $bytes = [System.Text.Encoding]::ASCII.GetBytes($nm)
  $hits = 0; $i = 0
  while ($true) {
    $cand = [System.Array]::IndexOf($b, [byte]$bytes[0], $i, $b.Length - $i)
    if ($cand -lt 0 -or ($cand + $bytes.Length) -gt $b.Length) { break }
    $ok = $true
    for ($k = 1; $k -lt $bytes.Length; $k++) { if ($b[$cand + $k] -ne $bytes[$k]) { $ok = $false; break } }
    if (-not $ok) { $i = $cand + 1; continue }
    # require NUL terminator to be a name field
    $nulAt = $cand + $bytes.Length
    if ($nulAt -lt $b.Length -and $b[$nulAt] -eq 0) {
      $hits++
      $full = $nm
      $e = $nulAt
      $suffix = ''
      $ctx = @()
      foreach ($delta in 16, 12) {
        $cs = $cand - $delta
        if ($cs -ge 4) {
          $cid = U32 $b $cs
          if ($ids.ContainsKey($cid)) { $ctx += ('chunk0x{0:X3}={1}@{2}' -f $cid, $ids[$cid], $cand) }
        }
      }
      "{0,-12} off={1,10} {2}" -f $nm, $cand, ($ctx -join ' | ')
    }
    $i = $cand + 1
  }
  "total NUL-terminated '$nm': $hits"
}
foreach ($nm in $LooseNames) {
  $bytes = [System.Text.Encoding]::ASCII.GetBytes($nm)
  $hits = 0; $i = 0
  while ($true) {
    $cand = [System.Array]::IndexOf($b, [byte]$bytes[0], $i, $b.Length - $i)
    if ($cand -lt 0 -or ($cand + $bytes.Length) -gt $b.Length) { break }
    $ok = $true
    for ($k = 1; $k -lt $bytes.Length; $k++) { if ($b[$cand + $k] -ne $bytes[$k]) { $ok = $false; break } }
    if (-not $ok) { $i = $cand + 1; continue }
    $e = $cand + $bytes.Length
    $full = $nm
    while ($e -lt $b.Length -and $e -lt ($cand + 16) -and $b[$e] -ne 0) { $full += [char]$b[$e]; $e++ }
    $ctx = @()
    foreach ($delta in 16, 12) {
      $cs = $cand - $delta
      if ($cs -ge 4) {
        $cid = U32 $b $cs
        if ($ids.ContainsKey($cid)) { $ctx += ('chunk0x{0:X3}={1}' -f $cid, $ids[$cid]) }
      }
    }
    $hits++
    "{0,-12} off={1,10} full='{2}' {3}" -f $nm, $cand, $full, ($ctx -join ' | ')
    $i = $cand + 1
  }
  "total '$nm*': $hits"
}
