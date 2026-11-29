# R7-BigGrep.ps1 - list every entry in the deployed .big that contains a regex, and count matches.
#
# WHY: the deployed archive is the only thing the game reads. "The dropdown showed N entries" is a
# claim about rendered pixels; "the archive defines N PlayableSide templates" is a claim about data.
# These are different claims and this project has confused them before (INTEGRATOR PASS2 marked the
# faction picker VERIFIED from INI text alone).
#
# byte-grepping the whole .big is unreliable because *.bak* files get packed too, so this filters
# entries by name first and only searches the ones you ask for.
#
# USAGE: -Big <path> -NameLike '*PlayerTemplate*' -Pattern '^\s*PlayerTemplate\s'
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [string]$NameLike = '*',
  [string]$Pattern = '',
  [int]$Head = 0
)
$ErrorActionPreference = 'Stop'
$bytes = [System.IO.File]::ReadAllBytes($Big)
function BE32([byte[]]$a, [int]$i) { [uint32](([uint32]$a[$i] -shl 24) -bor ([uint32]$a[$i+1] -shl 16) -bor ([uint32]$a[$i+2] -shl 8) -bor [uint32]$a[$i+3]) }
if ([System.Text.Encoding]::ASCII.GetString($bytes, 0, 4) -ne 'BIGF') { throw 'not a BIGF archive' }
$n = [int](BE32 $bytes 8)
$i = 16
$entries = @()
for ($k = 0; $k -lt $n; $k++) {
  $off = [int](BE32 $bytes $i); $sz = [int](BE32 $bytes ($i + 4)); $i += 8
  $j = $i; while ($bytes[$j] -ne 0) { $j++ }
  $nm = [System.Text.Encoding]::ASCII.GetString($bytes, $i, $j - $i); $i = $j + 1
  $entries += [pscustomobject]@{ Path = $nm; Off = $off; Size = $sz }
}
Write-Output ("archive entries: {0}" -f $n)
$sel = @($entries | Where-Object { $_.Path -like $NameLike })
Write-Output ("matching '{0}': {1}" -f $NameLike, $sel.Count)
foreach ($e in $sel) {
  $txt = [System.Text.Encoding]::ASCII.GetString($bytes, $e.Off, $e.Size)
  if ($Pattern) {
    $m = [regex]::Matches($txt, $Pattern)
    Write-Output ("  {0}  size={1}  matches={2}" -f $e.Path, $e.Size, $m.Count)
    if ($Head -gt 0) {
      $ln = $txt -split "`r?`n"
      $shown = 0
      for ($x = 0; $x -lt $ln.Count -and $shown -lt $Head; $x++) {
        if ($ln[$x] -match $Pattern) { Write-Output ("      L{0}: {1}" -f ($x + 1), $ln[$x].TrimEnd()); $shown++ }
      }
    }
  } else {
    Write-Output ("  {0}  size={1}" -f $e.Path, $e.Size)
  }
}
