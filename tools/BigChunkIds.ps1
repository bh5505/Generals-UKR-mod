# BigChunkIds.ps1 - histogram of (chunk id, size) pairs for ids in a set, across a .big
param(
  [Parameter(Mandatory=$true)][string]$BigPath,
  [Parameter(Mandatory=$true)][int[]]$Ids
)
$ErrorActionPreference = 'Stop'
$all = [System.IO.File]::ReadAllBytes($BigPath)
$s = [System.Text.Encoding]::GetEncoding(28591).GetString($all)
$hist = @{}
foreach ($id in $Ids) {
  $sig0 = [string][char]($id -band 0xFF) + [char]($id -shr 8) + [char]0 + [char]0
  $pos = 0
  while (($idx = $s.IndexOf($sig0, $pos, [System.StringComparison]::Ordinal)) -ge 0) {
    # read size (next 4 bytes) - must be plausible (< 10MB) and aligned-ish
    if ($idx + 8 -le $s.Length) {
      $sz = [int]$s[$idx+4] -bor ([int]$s[$idx+5] -shl 8) -bor ([int]$s[$idx+6] -shl 16) -bor ([int]$s[$idx+7] -shl 24)
      if ($sz -ge 0 -and $sz -lt 10000000) {
        $k = "{0:X8}={1}" -f $id, $sz
        if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k] = 1 }
      }
    }
    $pos = $idx + 1
  }
}
$hist.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object { Write-Output ("{0,6}  {1}" -f $_.Value, $_.Key) }
