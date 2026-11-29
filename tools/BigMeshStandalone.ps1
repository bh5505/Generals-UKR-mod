# BigMeshStandalone.ps1 - find MESH_HEADER3 chunks whose ContainerName is empty (standalone prototype = MeshName)
param(
  [Parameter(Mandatory=$true)][string]$BigPath,
  [string]$Filter = '',
  [int]$MaxHits = 20000
)
$ErrorActionPreference = 'Stop'
$all = [System.IO.File]::ReadAllBytes($BigPath)
$s = [System.Text.Encoding]::GetEncoding(28591).GetString($all)
# MESH_HEADER3: id 1F 00 00 00, size 74 00 00 00 (116)
$sig = [string][char]31+[char]0+[char]0+[char]0+[char]116+[char]0+[char]0+[char]0
$pos = 0; $found = 0; $standalone = 0
while (($idx = $s.IndexOf($sig, $pos, [System.StringComparison]::Ordinal)) -ge 0 -and $found -lt $MaxHits) {
  $found++
  $meshNameOff = $idx + 8 + 8   # chunk hdr(8) + version(4) + attributes(4)
  $contOff = $meshNameOff + 16
  $mn = $s.Substring($meshNameOff, 16)
  $cn = $s.Substring($contOff, 16)
  $mc = $mn.IndexOf([char]0); $mn = if ($mc -ge 0) { $mn.Substring(0, $mc) } else { $mn }
  $cc = $cn.IndexOf([char]0); $cn = if ($cc -ge 0) { $cn.Substring(0, $cc) } else { $cn }
  if ($mn -match '^[A-Za-z0-9_]+$') {
    if ($cn -eq '') {
      $standalone++
      if ($Filter -eq '' -or $mn -like $Filter) {
        Write-Output ("STANDALONE {0} (idx {1})" -f $mn, $idx)
      }
    }
  }
  $pos = $idx + 1
}
Write-Output ("mesh headers scanned: {0}, standalone (empty container): {1}" -f $found, $standalone)
