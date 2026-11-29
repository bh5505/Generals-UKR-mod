# BigMoreNames.ps1 - scan for COLLECTION_HEADER (0x421, 32B) and LODMODEL_HEADER (0x401, 22B) names
param(
  [Parameter(Mandatory=$true)][string]$BigPath,
  [int]$MaxHits = 8000
)
$ErrorActionPreference = 'Stop'
$all = [System.IO.File]::ReadAllBytes($BigPath)
$s = [System.Text.Encoding]::GetEncoding(28591).GetString($all)
function Scan([string]$sig, [string]$label, [int]$nameOff) {
  $pos = 0; $found = 0
  while (($idx = $s.IndexOf($sig, $pos, [System.StringComparison]::Ordinal)) -ge 0 -and $found -lt $script:MaxHits) {
    $no = $idx + $nameOff
    if ($no + 16 -le $s.Length) {
      $raw = $s.Substring($no, 16)
      $cut = $raw.IndexOf([char]0)
      $nm = if ($cut -ge 0) { $raw.Substring(0, $cut) } else { $raw }
      if ($nm -match '^[A-Za-z0-9_]+$') {
        Write-Output ("{0}  {1}" -f $label, $nm)
        $found++
      }
    }
    $pos = $idx + 1
  }
  Write-Output ("== {0} total: {1}" -f $label, $found)
}
# COLLECTION_HEADER: id 21 04 00 00, size 20 00 00 00 (32)
Scan ([string][char]33+[char]4+[char]0+[char]0+[char]32+[char]0+[char]0+[char]0) 'COLLECTION' 12
# LODMODEL_HEADER: id 01 04 00 00, size 16 00 00 00 (22)
Scan ([string][char]1+[char]4+[char]0+[char]0+[char]22+[char]0+[char]0+[char]0) 'LODMODEL' 12
